import Foundation

/// What a screen asks of one service, when somebody looks at it. None of it holds up a reading of the round.
extension Engine {
    /// When the service starts, by the file that defines it. Nothing without a file that can be read. Of one of
    /// Apple's whose file is not known yet it is asked for first, and `services` names it from then on.
    public func definition(of id: ServiceID) async -> ServiceDefinition? {
        guard let known = service(id) else { return nil }
        var path = known.definition
        if path == nil, known.isApples, known.isPrinted {
            path = await ask(definitionAsker, for: id)?.definition
        }
        // macOS would ask before a file in a guarded folder is opened.
        guard let path, !OwnerRule(home: home).isGuarded(path) else { return nil }
        let reader = definitions
        return await definitionFileAsker.ask { reader.read(path).value }
    }

    /// The print of one service of Apple's, with its count of runs: they are not read each minute (plan 04, D6). Ask
    /// for one after the other, and after `runsAreFree`: nothing also while the one before is not answered.
    public func runs(of id: ServiceID) async -> ServiceDetail? {
        guard service(id)?.isPrinted == true else { return nil }
        return await ask(runsAsker, for: id)
    }

    /// Waits until the print of the runs before has come, also one that came too late for who asked for it.
    func runsAreFree() async {
        await runsAsker.free()
    }

    private func ask(_ asker: Asker<ServiceDetail>, for id: ServiceID) async -> ServiceDetail? {
        let reader = serviceDetail
        let detail = await asker.ask { reader.read(id.label, in: id.domain).value }
        if let file = detail?.definition { note(definition: file, of: id) }
        return detail
    }
}
