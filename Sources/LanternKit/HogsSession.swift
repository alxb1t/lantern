/// The Hogs view for as long as the app lives: which list and which period are chosen on it, and what it was told of
/// the engine. It says what the view shows each time that this is new.
@MainActor
public final class HogsSession {
    private let engine: Engine?
    private let show: @MainActor (HogsContent) -> Void

    /// Both stay until the app ends.
    private var list = HogsList.processes
    private var period = HogsPeriod.day
    private var shown: HogsContent?

    public init(_ app: AppEngine, show: @escaping @MainActor (HogsContent) -> Void) {
        engine = app.engine
        self.show = show
    }

    /// What the view shows now.
    public var content: HogsContent { HogsContent(list: list, period: period) }

    /// Lasts for as long as the Hogs view is seen, until its task is cancelled.
    public func follow() async {
        tell()
    }

    public func choose(_ list: HogsList) {
        self.list = list
        tell()
    }

    public func choose(_ period: HogsPeriod) {
        self.period = period
        tell()
    }

    /// The view is left, or the window closes: nothing that was said is taken to be on screen still.
    public func leave() {
        shown = nil
    }

    private func tell() {
        let content = content
        guard content != shown else { return }
        shown = content
        show(content)
    }
}
