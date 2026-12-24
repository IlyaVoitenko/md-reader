import AppKit
import SwiftUI
import UniformTypeIdentifiers
import WebKit

/// Rendered Markdown, shown in a web view styled by `preview.css`.
struct PreviewView: NSViewRepresentable {
    let html: String
    let fileURL: URL?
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
        context.coordinator.show(html: html, fileURL: fileURL)
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate {
        weak var webView: WKWebView?
        private var baseURL: URL?
        private var isLoaded = false
        private var shownHTML: String?
        private var pendingHTML = ""

        func show(html: String, fileURL: URL?) {
            pendingHTML = html
            let base = LocalImageSchemeHandler.baseURL(forDocumentAt: fileURL)
            if base != baseURL || webView?.url == nil {
                // First load, or the file moved: reload the page shell so
                // relative image paths resolve against the new folder.
                baseURL = base
                isLoaded = false
                shownHTML = nil
                webView?.loadHTMLString(PreviewPage.shell, baseURL: base)
            } else if isLoaded {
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
    /// The empty page the rendered Markdown is injected into.
    static let shell: String = {
        let css = Bundle.main.url(forResource: "preview", withExtension: "css")
            .flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
        return """
        <!doctype html>
        <html>
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <style>\(css)</style>
        </head>
        <body><article id="content" class="markdown"></article></body>
        </html>
        """
    }()

    /// Swaps in new HTML, then gives headings GitHub-style ids (for `#anchor`
    /// links) and an index (for the outline).
    static let updateScript = """
        const root = document.getElementById('content');
        root.innerHTML = html;
        const seen = new Map();
        root.querySelectorAll('h1,h2,h3,h4,h5,h6').forEach((heading, index) => {
            heading.dataset.index = index;
            let slug = heading.textContent.trim().toLowerCase()
                .replace(/[^\\p{L}\\p{N}\\s_-]/gu, '').replace(/\\s+/g, '-');
            const count = seen.get(slug) ?? 0;
            seen.set(slug, count + 1);
            heading.id = count === 0 ? slug : `${slug}-${count}`;
        });
        root.querySelectorAll('input[type=checkbox]').forEach((box) => {
            box.disabled = true;
            box.closest('li')?.classList.add('task');
        });
        root.querySelectorAll('table').forEach((table) => {
            if (table.parentElement.className === 'table-wrap') return;
            const wrap = document.createElement('div');
            wrap.className = 'table-wrap';
            table.replaceWith(wrap);
            wrap.appendChild(table);
        });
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
