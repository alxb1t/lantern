/// The code folders, as the user changes them in the settings.
extension Engine {
    /// Adds them behind those that are there, and none twice. Their projects are read with the next scan. Where the
    /// change cannot be written the list stays as it was, and this throws the reason.
    public func add(codeFolders new: [String]) throws {
        // Before the list is the user's own: a list that is there is never looked for.
        lookForCodeFolders()
        defer { tell(.scan) }
        try settings.change { $0.add(codeFolders: new) }
    }

    /// Takes one from the list. Its projects leave the last scan, the record and Disk at once, but for those that lie in
    /// another folder of the list. Nothing on disk is touched. Where the change cannot be written nothing of this is
    /// done, and this throws the reason.
    public func remove(codeFolder: String) throws {
        lookForCodeFolders()
        let removed = CodeFolder.plain(codeFolder)
        defer { tell(.scan) }
        try settings.change { $0.remove(codeFolder: removed) }
        if let last = scanState.last {
            let left = last.without([removed], keeping: settings.now.codeFolders ?? [])
            if left != last { keep(left) }
        }
    }
}
