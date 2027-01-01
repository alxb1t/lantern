/// Gives way again and again until this is so, on the actor of the test. A test whose time limit is over ends here.
func yield(isolation: isolated (any Actor)? = #isolation, until isSo: () -> Bool) async throws {
    while !isSo() {
        try Task.checkCancellation()
        await Task.yield()
    }
}
