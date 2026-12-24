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

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        // Scripts inside the document never run; the app's own calls still do.
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        configuration.setURLSchemeHandler(LocalImageSchemeHandler(), forURLScheme: LocalImageSchemeHandler.scheme)

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.setValue(false, forKey: "drawsBackground")
        webView.allowsMagnification = true

        context.coordinator.webView = webView
        controller.webView = webView
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        controller.webView = webView
        context.coordinator.show(html: html, fileURL: fileURL, style: style)
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate {
        weak var webView: WKWebView?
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
                    webView?.callAsyncJavaScript(
                        PreviewPage.styleScript,
                        arguments: ["variables": style.cssVariables],
                        in: nil,
                        in: .page
                    )
                }
                applyPending()
            }
        }

        private func applyPending() {
            guard pendingHTML != shownHTML else { return }
            shownHTML = pendingHTML
            // Replacing the article in place keeps the scroll position.
            webView?.callAsyncJavaScript(
                PreviewPage.updateScript,
                arguments: ["html": pendingHTML],
                in: nil,
                in: .page
            )
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            isLoaded = true
            applyPending()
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
                    webView.callAsyncJavaScript(
                        "document.getElementById(id)?.scrollIntoView({behavior: 'smooth'})",
                        arguments: ["id": fragment.removingPercentEncoding ?? fragment],
                        in: nil,
                        in: .page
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

/// Lets the outline scroll the preview.
@MainActor
final class PreviewController {
    weak var webView: WKWebView?

    func scrollToHeading(_ index: Int) {
        webView?.callAsyncJavaScript(
            "document.querySelector(`[data-index=\"${index}\"]`)?.scrollIntoView({behavior: 'smooth', block: 'start'})",
            arguments: ["index": index],
            in: nil,
            in: .page
        )
    }
}

enum PreviewPage {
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
        """#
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
