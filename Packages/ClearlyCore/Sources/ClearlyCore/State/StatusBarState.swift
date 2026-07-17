import Foundation

public final class StatusBarState: ObservableObject {
    /// Full-document markdown strip/count is expensive; debounce only past this
    /// size so short docs stay snappy and existing unit tests stay synchronous.
    public static let debounceThresholdUTF16Length = 8_000
    public static let debounceInterval: TimeInterval = 0.3

    @Published public private(set) var counts: MarkdownStats.Counts = .empty

    private var lastText: String = ""
    private var lastSelection: NSRange = NSRange(location: 0, length: 0)
    private var cachedTotals: MarkdownStats.Counts = .empty
    private var hasCachedTotals = false
    private var recomputeWork: DispatchWorkItem?

    public init() {}

    /// Replace the cached document text and recompute. Selection length is
    /// preserved if it still fits inside the new text; otherwise it collapses.
    /// Large documents debounce the full-document stats pass so typing stays
    /// responsive; selection updates still use the last completed totals.
    public func updateText(_ text: String) {
        lastText = text
        hasCachedTotals = false
        let nsLength = (text as NSString).length
        if lastSelection.location + lastSelection.length > nsLength {
            lastSelection = NSRange(location: 0, length: 0)
        }
        scheduleRecomputeAll(immediate: nsLength < Self.debounceThresholdUTF16Length)
    }

    /// Replace just the selection range. Caller passes the current text so
    /// the cache stays consistent (selection events fire faster than the
    /// debounced text-binding write).
    public func updateSelection(_ range: NSRange, in text: String) {
        lastText = text
        lastSelection = range
        if hasCachedTotals {
            recomputeSelectionOnly()
        } else if (text as NSString).length < Self.debounceThresholdUTF16Length {
            recomputeWork?.cancel()
            recomputeAll()
        }
        // Else: a debounced full recompute is already pending; selection counts
        // will catch up when it finishes.
    }

    /// Clear selection without changing the cached text — used when the
    /// document switches or the editor is dismissed.
    public func resetSelection() {
        lastSelection = NSRange(location: 0, length: 0)
        if hasCachedTotals {
            recomputeSelectionOnly()
        } else {
            recomputeWork?.cancel()
            recomputeAll()
        }
    }

    /// Flush any pending debounced recompute. Used by tests and document close.
    public func flushPendingRecompute() {
        recomputeWork?.cancel()
        recomputeWork = nil
        recomputeAll()
    }

    private func scheduleRecomputeAll(immediate: Bool) {
        recomputeWork?.cancel()
        if immediate {
            recomputeAll()
            return
        }
        let work = DispatchWorkItem { [weak self] in
            self?.recomputeAll()
        }
        recomputeWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.debounceInterval, execute: work)
    }

    private func recomputeAll() {
        counts = MarkdownStats.compute(text: lastText, selectedRange: lastSelection)
        cachedTotals = MarkdownStats.Counts(
            totalWords: counts.totalWords,
            totalChars: counts.totalChars,
            totalReadingSeconds: counts.totalReadingSeconds,
            selectionWords: 0,
            selectionChars: 0,
            hasSelection: false
        )
        hasCachedTotals = true
    }

    private func recomputeSelectionOnly() {
        let selection = selectionCounts()
        counts = MarkdownStats.Counts(
            totalWords: cachedTotals.totalWords,
            totalChars: cachedTotals.totalChars,
            totalReadingSeconds: cachedTotals.totalReadingSeconds,
            selectionWords: selection.words,
            selectionChars: selection.chars,
            hasSelection: selection.hasSelection
        )
    }

    private func selectionCounts() -> (words: Int, chars: Int, hasSelection: Bool) {
        let nsText = lastText as NSString
        guard lastSelection.length > 0,
              lastSelection.location >= 0,
              lastSelection.location + lastSelection.length <= nsText.length else {
            return (0, 0, false)
        }

        let selectedText = nsText.substring(with: lastSelection)
        let selected = MarkdownStats.compute(text: selectedText, selectedRange: NSRange())
        return (selected.totalWords, selected.totalChars, true)
    }
}
