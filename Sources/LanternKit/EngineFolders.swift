/// The code folders, as the user changes them in the settings.
extension Engine {
    /// Adds them behind those that are there, and none twice. Their projects are read with the next scan. One that cannot
    /// be written holds, and this throws the reason.
    public func add(codeFolders new: [String]) throws {
        // Before the list is the user's own: a list that is there is never looked for.
        lookForCodeFolders()
        defer { tell(.scan) }
        try settings.change { $0.add(codeFolders: new) }
    }
}
