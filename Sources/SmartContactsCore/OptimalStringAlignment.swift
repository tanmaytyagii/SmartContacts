/// Restricted Damerau-Levenshtein distance (Optimal String Alignment).
///
/// Insertions, deletions, substitutions and adjacent transpositions cost one.
/// OSA permits each substring to be edited at most once in an optimal
/// alignment. It differs from unrestricted Damerau-Levenshtein distance.
public enum OptimalStringAlignment {
    /// Returns the distance over Swift Characters when it is within the
    /// nonnegative budget. The strings are compared as supplied, without
    /// name normalization. Returns nil for a negative or exceeded budget.
    public static func distance(_ lhs: String, _ rhs: String, maximumDistance: Int) -> Int? {
        guard maximumDistance >= 0 else { return nil }
        return distance(Array(lhs), Array(rhs), maximumDistance: maximumDistance)
    }

    static func distance(_ lhs: [Character], _ rhs: [Character], maximumDistance: Int) -> Int? {
        guard maximumDistance >= 0, abs(lhs.count - rhs.count) <= maximumDistance else { return nil }

        // Distance is symmetric. Use the shorter operand for the row storage.
        let left = lhs.count >= rhs.count ? lhs : rhs
        let right = lhs.count >= rhs.count ? rhs : lhs
        guard !right.isEmpty else { return left.count }

        // Substituting shared positions and inserting/deleting the remainder
        // costs at most the longer length. Capping also handles Int.max budgets.
        let limit = min(maximumDistance, left.count)
        let outside = limit + 1
        // Allocate separate row storage before rotating the three mutable rows.
        var beforePrevious = Array(repeating: outside, count: right.count + 1)
        var previous = Array(repeating: outside, count: right.count + 1)
        var current = Array(repeating: outside, count: right.count + 1)
        for column in 0...min(limit, right.count) {
            previous[column] = column
        }

        var previousRowMinimum = 0
        for (index, character) in left.enumerated() {
            let row = index + 1
            // Only cells whose prefix length difference is within the budget
            // can contribute to an accepted alignment.
            let first = max(1, row - limit)
            let last = row >= right.count ? right.count : row + min(limit, right.count - row)
            current[0] = row <= limit ? row : outside
            if first > 1 { current[first - 1] = outside }
            if last < right.count { current[last + 1] = outside }

            var minimum = current[0]
            for column in first...last {
                let substitution = previous[column - 1] + (character == right[column - 1] ? 0 : 1)
                var value = min(outside, previous[column] + 1, current[column - 1] + 1, substitution)
                if row > 1, column > 1,
                   character == right[column - 2], left[row - 2] == right[column - 1] {
                    value = min(value, beforePrevious[column - 2] + 1)
                }
                current[column] = value
                minimum = min(minimum, value)
            }

            // A transposition can advance by two rows. Two consecutive rows
            // outside the budget cannot be crossed by any accepted alignment.
            guard minimum <= limit || previousRowMinimum <= limit else { return nil }
            previousRowMinimum = minimum
            swap(&beforePrevious, &previous)
            swap(&previous, &current)
        }

        let result = previous[right.count]
        return result <= limit ? result : nil
    }
}
