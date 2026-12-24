import AppKit
import SwiftUI
import UniformTypeIdentifiers
import WebKit

/// Rendered Markdown, shown in a web view styled by `preview.css`.
struct PreviewView: NSViewRepresentable {
    let html: String
    let fileURL: URL?
    let style: ReaderStyle
    let controller: PreviewController
    /// Called with the index of the heading the reader has scrolled to.
    var onSectionChange: (Int?) -> Void = { _ in }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        // Scripts inside the document never run; the app's own calls still do.
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        configuration.setURLSchemeHandler(LocalImageSchemeHandler(), forURLScheme: LocalImageSchemeHandler.scheme)

        let messages = WeakMessageHandler()
        messages.target = context.coordinator
        configuration.userContentController.add(messages, contentWorld: PreviewPage.world, name: PreviewPage.messageName)

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.setValue(false, forKey: "drawsBackground")
        webView.allowsMagnification = true

        context.coordinator.webView = webView
        context.coordinator.controller = controller
        controller.webView = webView
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        controller.webView = webView
        context.coordinator.onSectionChange = onSectionChange
        context.coordinator.show(html: html, fileURL: fileURL, style: style)
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        weak var webView: WKWebView?
        weak var controller: PreviewController?
        var onSectionChange: (Int?) -> Void = { _ in }

        private var baseURL: URL?
        private var isLoaded = false
        private var shownHTML: String?
        private var pendingHTML = ""
        private var style: ReaderStyle?

        func show(html: String, fileURL: URL?, style: ReaderStyle) {
            pendingHTML = html
            let styleChanged = style != self.style
            self.style = style

            let base = LocalImageSchemeHandler.baseURL(forDocumentAt: fileURL)
            if base != baseURL || webView?.url == nil {
                // First load, or the file moved: reload the page shell so
                // relative image paths resolve against the new folder.
                baseURL = base
                isLoaded = false
                shownHTML = nil
                webView?.loadHTMLString(PreviewPage.shell(style: style), baseURL: base)
            } else if isLoaded {
                if styleChanged {
                    run(PreviewPage.styleScript, ["variables": style.cssVariables])
                }
                applyPending()
            }
        }

        private func run(_ script: String, _ arguments: [String: Any] = [:]) {
            webView?.callAsyncJavaScript(script, arguments: arguments, in: nil, in: PreviewPage.world)
        }

        private func applyPending() {
            guard pendingHTML != shownHTML else { return }
            let isReplacement = shownHTML != nil
            shownHTML = pendingHTML
            // Replacing the article in place keeps the scroll position.
            run(PreviewPage.updateScript, ["html": pendingHTML])
            if isReplacement {
                controller?.onContentReplaced?()
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            isLoaded = true
            run(PreviewPage.trackingScript)
            applyPending()
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let body = message.body as? [String: Any], let section = body["section"] as? Int else { return }
            onSectionChange(section >= 0 ? section : nil)
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.cancel)
                return
            }
            let isLocal = url.scheme == LocalImageSchemeHandler.scheme

            guard navigationAction.navigationType == .linkActivated else {
                // Only the page shell itself may load; nothing may navigate away.
                decisionHandler(isLocal || url.scheme == "about" ? .allow : .cancel)
                return
            }

            decisionHandler(.cancel)
            if isLocal {
                if let fragment = url.fragment, url.path == webView.url?.path {
                    run(
                        "document.getElementById(id)?.scrollIntoView({behavior: 'smooth'})",
                        ["id": fragment.removingPercentEncoding ?? fragment]
                    )
                } else {
                    openLocalFile(URL(fileURLWithPath: url.path))
                }
            } else if let scheme = url.scheme, ["http", "https", "mailto"].contains(scheme) {
                NSWorkspace.shared.open(url)
            }
        }

        private func openLocalFile(_ file: URL) {
            guard FileManager.default.fileExists(atPath: file.path) else { return }
            if UTType(filenameExtension: file.pathExtension)?.conforms(to: .markdown) == true {
                NSDocumentController.shared.openDocument(withContentsOf: file, display: true) { _, _, _ in }
            } else {
                NSWorkspace.shared.open(file)
            }
        }
    }
}

/// Keeps the web view's message handler from retaining the coordinator.
private final class WeakMessageHandler: NSObject, WKScriptMessageHandler {
    weak var target: WKScriptMessageHandler?

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(userContentController, didReceive: message)
    }
}

/// What the rest of the window can ask the preview to do.
@MainActor
final class PreviewController {
    weak var webView: WKWebView?
    /// Called when the document text changes under a preview that was already showing it.
    var onContentReplaced: (() -> Void)?

    var isAvailable: Bool { webView?.window != nil }

    @discardableResult
    private func call(_ script: String, _ arguments: [String: Any] = [:]) async -> Any? {
        guard let webView else { return nil }
        return try? await webView.callAsyncJavaScript(script, arguments: arguments, in: nil, contentWorld: PreviewPage.world)
    }

    private func run(_ script: String, _ arguments: [String: Any] = [:]) {
        webView?.callAsyncJavaScript(script, arguments: arguments, in: nil, in: PreviewPage.world)
    }

    func scrollToHeading(_ index: Int) {
        run(
            "document.querySelector(`[data-index=\"${index}\"]`)?.scrollIntoView({behavior: 'smooth', block: 'start'})",
            ["index": index]
        )
    }

    // MARK: Find

    /// Selects the next (or previous) match. Returns `false` when there is none.
    func find(_ text: String, backwards: Bool = false) async -> Bool {
        guard let webView, !text.isEmpty else { return false }
        let configuration = WKFindConfiguration()
        configuration.backwards = backwards
        configuration.wraps = true
        configuration.caseSensitive = false
        let result = try? await webView.find(text, configuration: configuration)
        return result?.matchFound ?? false
    }

    func clearSelection() {
        run("getSelection().removeAllRanges()")
    }

    // MARK: Print and PDF

    /// Opens the print dialog, or writes a paginated PDF when `url` is given.
    func print(savingTo url: URL? = nil) {
        guard let webView, let window = webView.window else { return }
        let info = NSPrintInfo.shared.copy() as! NSPrintInfo
        info.topMargin = 54
        info.bottomMargin = 54
        info.leftMargin = 60
        info.rightMargin = 60
        info.horizontalPagination = .fit
        info.verticalPagination = .automatic
        info.isVerticallyCentered = false
        if let url {
            info.jobDisposition = .save
            info.dictionary().setObject(url, forKey: NSPrintInfo.AttributeKey.jobSavingURL as NSCopying)
        }
        let operation = webView.printOperation(with: info)
        operation.showsPrintPanel = url == nil
        operation.showsProgressPanel = true
        operation.view?.frame = webView.bounds
        operation.runModal(for: window, delegate: nil, didRun: nil, contextInfo: nil)
    }

    // MARK: Read aloud

    /// Numbers the paragraphs and headings that can be read aloud. Returns
    /// their text and the index of the first one currently on screen.
    ///
    /// `resume` is the block reading stopped in last time; `resumeVisible`
    /// says whether that block is still on screen.
    func prepareSpeech(resume: Int?) async -> (blocks: [String], start: Int, resumeVisible: Bool)? {
        guard
            let result = await call(PreviewPage.prepareSpeechScript, ["resume": resume ?? -1]) as? [String: Any],
            let blocks = result["texts"] as? [String],
            let start = result["start"] as? Int,
            !blocks.isEmpty
        else { return nil }
        return (blocks, start, result["resumeVisible"] as? Bool ?? false)
    }

    /// Marks the block being read and, within it, the word being spoken.
    func markSpeech(block: Int, word: NSRange?, scroll: Bool) {
        run(
            PreviewPage.markSpeechScript,
            [
                "index": block,
                "location": word?.location ?? -1,
                "length": word?.length ?? 0,
                "scroll": scroll,
            ]
        )
    }

    func clearSpeech() {
        run(PreviewPage.clearSpeechScript)
    }
}

enum PreviewPage {
    /// The app's scripts run in their own world, apart from the document.
    static let world = WKContentWorld.defaultClient
    static let messageName = "reader"

    private static let css: String = Bundle.main.url(forResource: "preview", withExtension: "css")
        .flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""

    /// The empty page the rendered Markdown is injected into. The style is
    /// baked in so the first paint already has the right colors.
    static func shell(style: ReaderStyle) -> String {
        let variables = style.cssVariables
            .map { "\($0.key): \($0.value)" }
            .sorted()
            .joined(separator: "; ")
        return """
        <!doctype html>
        <html style='\(variables)'>
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <style>\(css)</style>
        </head>
        <body><article id="content" class="markdown"></article></body>
        </html>
        """
    }

    /// Applies a new theme, typeface or text size to the loaded page.
    static let styleScript = """
        for (const [name, value] of Object.entries(variables)) {
            document.documentElement.style.setProperty(name, value);
        }
        """

    /// Reports which heading the reader has scrolled past, for the outline.
    static let trackingScript = """
        let scheduled = false;
        let last = null;
        function report() {
            scheduled = false;
            let current = -1;
            for (const heading of document.querySelectorAll('[data-index]')) {
                if (heading.getBoundingClientRect().top > 96) break;
                current = Number(heading.dataset.index);
            }
            if (current === last) return;
            last = current;
            window.webkit.messageHandlers.reader.postMessage({ section: current });
        }
        window.mdReportSection = () => { last = null; report(); };
        addEventListener('scroll', () => {
            if (scheduled) return;
            scheduled = true;
            requestAnimationFrame(report);
        }, { passive: true });
        """

    /// Swaps in new HTML, then colors the code blocks that name a language.
    static let updateScript = #"""
        const KEYWORDS = new Set((
            'abstract as async await break case catch class const continue def default defer do elif else ' +
            'enum export extends extension false final finally fn for from func function guard if implements ' +
            'import in init interface internal is let match mut new nil null None override package private ' +
            'protocol pub public return self static struct super switch this throw throws true True False try ' +
            'type typealias typeof use var void where while with yield'
        ).split(' '));
        const HASH_COMMENTS = new Set([
            'python', 'py', 'ruby', 'rb', 'sh', 'bash', 'zsh', 'shell', 'yaml', 'yml', 'toml', 'r', 'perl',
            'makefile', 'dockerfile',
        ]);
        const PLAIN = new Set(['text', 'txt', 'plain', 'markdown', 'md', 'html', 'xml', 'css', 'diff']);

        function paint(code, lang) {
            const pattern = HASH_COMMENTS.has(lang)
                ? /(#[^\n]*)|("(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*')|\b(\d[\d_]*(?:\.\d+)?)\b|\b([A-Za-z_]\w*)\b/g
                : /(\/\*[\s\S]*?\*\/|\/\/[^\n]*)|("(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*'|`(?:\\.|[^`\\])*`)|\b(\d[\d_]*(?:\.\d+)?)\b|\b([A-Za-z_]\w*)\b/g;
            const text = code.textContent;
            const pieces = document.createDocumentFragment();
            let last = 0;
            for (const match of text.matchAll(pattern)) {
                const kind = match[1] ? 'c' : match[2] ? 's' : match[3] ? 'n'
                    : KEYWORDS.has(match[4]) ? 'k' : /^[A-Z]/.test(match[4]) ? 't' : null;
                if (!kind) continue;
                pieces.append(text.slice(last, match.index));
                const span = document.createElement('span');
                span.className = 'tok-' + kind;
                span.textContent = match[0];
                pieces.append(span);
                last = match.index + match[0].length;
            }
            pieces.append(text.slice(last));
            code.replaceChildren(pieces);
        }

        const root = document.getElementById('content');
        root.innerHTML = html;
        root.querySelectorAll('pre[data-lang] > code').forEach((code) => {
            const lang = code.parentElement.dataset.lang;
            if (!PLAIN.has(lang) && code.textContent.length < 200000) paint(code, lang);
        });
        document.getElementById('spoken-bar')?.setAttribute('hidden', '');
        window.mdReportSection?.();
        """#

    static let prepareSpeechScript = """
        const blocks = [...document.querySelectorAll('#content :is(h1, h2, h3, h4, h5, h6, p)')]
            .filter((block) => block.textContent.trim() !== '');
        document.querySelectorAll('[data-speak]').forEach((block) => block.removeAttribute('data-speak'));
        blocks.forEach((block, index) => { block.dataset.speak = index; });
        const start = blocks.findIndex((block) => block.getBoundingClientRect().bottom > 72);
        const rect = blocks[resume]?.getBoundingClientRect();
        const resumeVisible = Boolean(rect) && rect.bottom > 0 && rect.top < innerHeight;
        return { texts: blocks.map((block) => block.textContent), start: Math.max(0, start), resumeVisible };
        """

    static let markSpeechScript = """
        const block = document.querySelector(`[data-speak="${index}"]`);
        document.querySelectorAll('.speaking').forEach((other) => {
            if (other !== block) other.classList.remove('speaking');
        });
        let bar = document.getElementById('spoken-bar');
        if (!bar) {
            bar = document.createElement('div');
            bar.id = 'spoken-bar';
            bar.hidden = true;
            document.body.append(bar);
        }
        if (!block) { bar.hidden = true; return; }
        block.classList.add('speaking');
        if (scroll) block.scrollIntoView({ block: 'center', behavior: 'smooth' });
        if (location < 0 || length <= 0) { bar.hidden = true; return; }

        // Turn the character range within the block's text into a DOM range.
        const range = document.createRange();
        const walker = document.createTreeWalker(block, NodeFilter.SHOW_TEXT);
        const end = location + length;
        let offset = 0;
        let started = false;
        let complete = false;
        while (walker.nextNode()) {
            const node = walker.currentNode;
            const next = offset + node.length;
            if (!started && location < next) {
                range.setStart(node, location - offset);
                started = true;
            }
            if (started && end <= next) {
                range.setEnd(node, end - offset);
                complete = true;
                break;
            }
            offset = next;
        }
        const rect = complete ? range.getClientRects()[0] : null;
        if (!rect) { bar.hidden = true; return; }

        // Glide along a line; jump without animation to a new line.
        const top = Math.round(rect.bottom + scrollY - 1);
        const sameLine = !bar.hidden && Number(bar.dataset.top) === top;
        bar.style.transition = sameLine ? '' : 'none';
        bar.dataset.top = top;
        bar.style.transform = `translate(${rect.left + scrollX}px, ${top}px)`;
        bar.style.width = `${rect.width}px`;
        bar.hidden = false;
        """

    static let clearSpeechScript = """
        document.querySelectorAll('.speaking').forEach((block) => block.classList.remove('speaking'));
        document.getElementById('spoken-bar')?.setAttribute('hidden', '');
        """
}

/// Serves images that sit next to the Markdown file. A web view cannot read
/// `file://` resources from an HTML string, so relative paths go through this
/// scheme instead. Only media files are served.
final class LocalImageSchemeHandler: NSObject, WKURLSchemeHandler {
    static let scheme = "mdlocal"

    /// Base URL whose path is the document's folder, so relative links resolve.
    static func baseURL(forDocumentAt fileURL: URL?) -> URL {
        var components = URLComponents()
        components.scheme = scheme
        components.host = "document"
        components.path = fileURL?.path ?? "/untitled"
        return components.url ?? URL(string: "\(scheme)://document/untitled")!
    }

    func webView(_ webView: WKWebView, start urlSchemeTask: WKURLSchemeTask) {
        guard let url = urlSchemeTask.request.url else {
            urlSchemeTask.didFailWithError(URLError(.badURL))
            return
        }
        let file = URL(fileURLWithPath: url.path)
        guard
            let type = UTType(filenameExtension: file.pathExtension),
            type.conforms(to: .image) || type.conforms(to: .audiovisualContent),
            let data = try? Data(contentsOf: file)
        else {
            urlSchemeTask.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        let response = URLResponse(
            url: url,
            mimeType: type.preferredMIMEType,
            expectedContentLength: data.count,
            textEncodingName: nil
        )
        urlSchemeTask.didReceive(response)
        urlSchemeTask.didReceive(data)
        urlSchemeTask.didFinish()
    }

    func webView(_ webView: WKWebView, stop urlSchemeTask: WKURLSchemeTask) {}
}
