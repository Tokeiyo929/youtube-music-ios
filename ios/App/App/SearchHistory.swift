import Foundation
import Observation

@MainActor @Observable
final class SearchHistory {
    struct Undo {
        let message: String
        let restore: () -> Void
    }

    let termUndo = UndoWindow<Undo>()
    let matchUndo = UndoWindow<Undo>()
    var confirmingTerms = false
    var confirmingMatches = false

    var terms = LocalSearchHistory.all() {
        didSet {
            if terms.isEmpty { LocalSearchHistory.clearAll() }
            else { LocalSearchHistory.save(terms) }
        }
    }
    var matches = SongMatchHistoryStore.ordered() {
        didSet {
            if matches.isEmpty { SongMatchHistoryStore.clearAll() }
            else { SongMatchHistoryStore.rewrite(matches) }
        }
    }

    func record(_ term: String) {
        let updated = LocalSearchHistory.updated(terms, with: term)
        if updated != terms { terms = updated }
    }

    func record(_ entry: SongMatchHistoryEntry) {
        matches = SongMatchHistoryStore.appending(entry, into: matches)
    }

    func removeTerm(_ term: String) {
        guard let index = terms.firstIndex(of: term) else { return }
        terms = LocalSearchHistory.removing(term, from: terms)
        termUndo.snapshot = Undo(message: PlaybackState.searchRowDeleteUndoMessage(term: term)) { [weak self] in
            guard let self else { return }
            terms = LocalSearchHistory.restored(term, at: index, onto: terms)
        }
    }

    func clearTerms() {
        confirmingTerms = false
        let removed = terms
        terms = []
        termUndo.snapshot = Undo(message: PlaybackState.searchClearUndoMessage(count: removed.count)) { [weak self] in
            guard let self else { return }
            terms = LocalSearchHistory.restored(removed, onto: terms)
        }
    }

    func removeMatches(at offsets: IndexSet) {
        let removed = offsets.map { (index: $0, entry: matches[$0]) }
        var remaining = matches
        for index in offsets.reversed() { remaining.remove(at: index) }
        matches = remaining
        let message = PlaybackState.shazamRowDeleteUndoMessage(
            count: removed.count, title: removed.first?.entry.title, verdict: removed.first?.entry.verdict)
        matchUndo.snapshot = Undo(message: message) { [weak self] in
            guard let self else { return }
            var rows = matches
            for (index, entry) in removed {
                rows = SongMatchHistoryStore.restored(entry, at: index, onto: rows)
            }
            matches = rows
        }
    }

    func clearMatches() {
        confirmingMatches = false
        let removed = matches
        matches = []
        matchUndo.snapshot = Undo(message: PlaybackState.shazamClearUndoMessage(count: removed.count)) { [weak self] in
            guard let self else { return }
            matches = SongMatchHistoryStore.restored(removed, onto: matches)
        }
    }
}
