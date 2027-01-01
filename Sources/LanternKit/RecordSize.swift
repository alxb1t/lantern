/// How much there is in the record.
struct RecordSize {
    let bytes: Int
    let rows: Int
    /// Those since the first reading of the services, which found all of them.
    let serviceChanges: Int
}
