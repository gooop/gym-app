import SwiftUI

extension Array where Element: Identifiable {
    /// Moves the elements with `ids` (in that order) in front of `before`, or to the end.
    mutating func move(ids: [Element.ID], before: ReorderDifference<Element.ID, ReorderableSingleCollectionIdentifier>.Destination.Position) {
        let moved = ids.compactMap { id in first { $0.id == id } }
        removeAll { element in ids.contains { $0 == element.id } }
        if case .before(let id) = before, let index = firstIndex(where: { $0.id == id }) {
            insert(contentsOf: moved, at: index)
        } else {
            append(contentsOf: moved)
        }
    }
}
