import Foundation

public enum MermaidSupport {
    /// Base URL pointing to the bundle's resource directory,
    /// allowing WKWebView to load bundled JS files via relative <script src>.
    public static var resourceBaseURL: URL? {
        Bundle.main.resourceURL
    }

    /// Mermaid <script> tag + initialization JS for preview HTML.
    /// Vendored mermaid.min.js v11 — see Shared/Resources/mermaid.min.js
    ///
    /// Only injected when the body already contains a mermaid code fence, so
    /// ordinary documents don't pay the mermaid load cost — and a missing /
    /// broken mermaid bundle can't throw and skip later preview scripts.
    public static func scriptHTML(for htmlBody: String) -> String {
        guard htmlBody.contains("language-mermaid") else { return "" }
        // When the app bundle is unavailable (e.g. `swift test`), still emit the
        // init/fallback script so callers and unit tests can assert behavior.
        // In the real app, Bundle.main supplies mermaid.min.js.
        let srcTag: String
        if let mermaidURL = resourceURL(named: "mermaid.min.js") {
            srcTag = "<script src=\"\(mermaidURL)\"></script>\n"
        } else {
            srcTag = ""
        }

        return """
        \(srcTag)<script>
        (function() {
            if (typeof mermaid === 'undefined') { return; }
            try {
                var isDark = window.matchMedia('(prefers-color-scheme: dark)').matches;
                mermaid.initialize({
                    startOnLoad: false,
                    theme: isDark ? 'dark' : 'neutral',
                    securityLevel: 'antiscript'
                });
                document.querySelectorAll('pre code.language-mermaid').forEach(function(codeEl) {
                    var pre = codeEl.parentElement;
                    if (!pre) return;
                    var source = codeEl.textContent || '';
                    var container = document.createElement('div');
                    container.className = 'mermaid';
                    container.textContent = source;
                    var sp = pre.getAttribute('data-sourcepos');
                    if (sp) container.setAttribute('data-sourcepos', sp);
                    container.setAttribute('data-mermaid-source', source);
                    pre.replaceWith(container);
                });
                mermaid.run().then(function() {
                    window.__mermaidReady = true;
                    window.dispatchEvent(new Event('mermaid-ready'));
                    if (window._scheduleCacheRebuild) {
                        window._scheduleCacheRebuild();
                    }
                }).catch(function(err) {
                    console.warn('mermaid.run failed', err);
                    document.querySelectorAll('.mermaid').forEach(function(el) {
                        if (el.querySelector('svg')) return;
                        var fallback = document.createElement('pre');
                        fallback.className = 'mermaid-fallback';
                        fallback.textContent = el.getAttribute('data-mermaid-source') || el.textContent || '';
                        el.replaceWith(fallback);
                    });
                });
            } catch (err) {
                console.warn('mermaid init failed', err);
            }
        })();
        </script>
        """
    }

    private static func resourceURL(named name: String) -> String? {
        Bundle.main.url(forResource: name, withExtension: nil)?.absoluteString
    }
}

public enum MathSupport {
    // MathJax/Obsidian whitespace rule + markdown-it-katex "no digit after close" — blocks currency like `$5.12 on soda and $4.42`.
    public static let inlineMathPattern =
        #"(?<![\\$])\$(?![\s$])([^\n$]+?)(?<![\s\\$])\$(?![\d$])"#

    public static let displayMathPattern = #"\$\$(.+?)\$\$"#

    public static func scriptHTML(for htmlBody: String) -> String {
        guard htmlBody.contains("math-inline") || htmlBody.contains("math-block") else {
            return ""
        }

        guard let cssURL = Bundle.main.url(forResource: "katex.min.css", withExtension: nil)?.absoluteString,
              let jsURL = Bundle.main.url(forResource: "katex.min.js", withExtension: nil)?.absoluteString else {
            return ""
        }

        return """
        <link rel="stylesheet" href="\(cssURL)">
        <script src="\(jsURL)"></script>
        <script>
        (function() {
            if (!window.katex) { return; }
            function renderMath(el, displayMode) {
                var source = el.textContent || '';
                try {
                    katex.render(source, el, { displayMode: displayMode, throwOnError: false });
                } catch (err) {
                    el.classList.add('math-fallback');
                    el.textContent = source;
                }
            }
            document.querySelectorAll('.math-block').forEach(function(el) {
                renderMath(el, true);
            });
            document.querySelectorAll('.math-inline').forEach(function(el) {
                renderMath(el, false);
            });
        })();
        </script>
        """
    }
}
