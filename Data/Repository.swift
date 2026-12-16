import CloudKit
import CoreData
import Foundation

struct Snapshot {
  var rows = [UUID: Entry]()
  var erased = Set<UUID>()
  var conflicts = [UUID: [Entry]]()
}
protocol Repository {
  func read() async throws -> Snapshot
  func write(_ edits: [Entry], purge: Set<UUID>, files: [UUID: Data]) async throws
  func file(_ id: UUID) async throws -> Data
}
final class Store: Repository, @unchecked Sendable {
  let container: NSPersistentCloudKitContainer
  let context: NSManagedObjectContext
  let cloud: String?
  static func model() -> NSManagedObjectModel {
    let model = NSManagedObjectModel()
    model.versionIdentifiers = ["Yorunge1"]
    func entity(_ name: String, _ fields: [String: NSAttributeType]) -> NSEntityDescription {
      let entity = NSEntityDescription()
      entity.name = name
      entity.managedObjectClassName = "NSManagedObject"
      entity.properties = fields.keys.sorted().map { key in
        let a = NSAttributeDescription()
        a.name = key
        a.attributeType = fields[key]!
        a.isOptional = true
        a.allowsExternalBinaryDataStorage = key == "bytes"
        return a
      }
      let element = NSFetchIndexElementDescription(
        property: entity.propertiesByName["uid"]!, collationType: .binary)
      entity.indexes = [NSFetchIndexDescription(name: name + "ByID", elements: [element])]
      return entity
    }
    let record = entity(
      "Record",
      [
        "uid": .UUIDAttributeType, "body": .binaryDataAttributeType, "kind": .stringAttributeType,
        "changed": .dateAttributeType, "stamp": .UUIDAttributeType,
        "revision": .integer64AttributeType,
      ])
    let file = entity("Asset", ["uid": .UUIDAttributeType, "bytes": .binaryDataAttributeType])
    let grave = entity("Tombstone", ["uid": .UUIDAttributeType, "removed": .dateAttributeType])
    func pair(_ name: String, _ inverse: String, _ target: NSEntityDescription) {
      let one = NSRelationshipDescription()
      let many = NSRelationshipDescription()
      one.name = name
      one.destinationEntity = target
      one.maxCount = 1
      many.name = inverse
      many.destinationEntity = record
      many.maxCount = 0
      for x in [one, many] {
        x.isOptional = true
        x.deleteRule = .nullifyDeleteRule
      }
      one.inverseRelationship = many
      many.inverseRelationship = one
      record.properties.append(one)
      target.properties.append(many)
    }
    pair("parentRecord", "children", record)
    pair("asset", "owners", file)
    model.entities = [record, file, grave]
    return model
  }
  init(url: URL, cloud: String? = nil) throws {
    self.cloud = cloud
    container = NSPersistentCloudKitContainer(name: "Yorunge", managedObjectModel: Self.model())
    let d = NSPersistentStoreDescription(url: url)
    d.shouldMigrateStoreAutomatically = true
    d.shouldInferMappingModelAutomatically = true
    d.shouldAddStoreAsynchronously = false
    d.setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)
    d.setOption(true as NSNumber, forKey: NSPersistentStoreRemoteChangeNotificationPostOptionKey)
    if let cloud {
      d.cloudKitContainerOptions = NSPersistentCloudKitContainerOptions(containerIdentifier: cloud)
    }
    container.persistentStoreDescriptions = [d]
    var failure: Error?
    container.loadPersistentStores { _, error in failure = error }
    if let failure { throw failure }
    context = container.newBackgroundContext()
    context.transactionAuthor = "Yorunge"
    context.mergePolicy = NSErrorMergePolicy
  }
  private func objects(_ type: String, _ ids: Set<UUID>? = nil) throws -> [NSManagedObject] {
    let q = NSFetchRequest<NSManagedObject>(entityName: type)
    q.fetchBatchSize = 128
    if let ids, ids.isEmpty { return [] }
    if let ids { q.predicate = NSPredicate(format: "uid IN %@", Array(ids)) }
    return try context.fetch(q)
  }
  private var cache = [UUID: Entry]()
  func read() async throws -> Snapshot {
    try await context.perform { [self] in
      context.reset()
      var result = Snapshot()
      var next = [UUID: Entry]()
      result.erased = Set(try objects("Tombstone").compactMap { $0.value(forKey: "uid") as? UUID })
      var groups = [UUID: [Entry]]()
      for row in try objects("Record") {
        guard let id = row.value(forKey: "uid") as? UUID, !result.erased.contains(id),
          let stamp = row.value(forKey: "stamp") as? UUID,
          let data = row.value(forKey: "body") as? Data
        else { continue }
        let item = try cache[stamp] ?? RecordCodec.decode(data)
        guard item.id == id else { throw Problem("Kayıt kimliği tutarsız.") }
        next[stamp] = item
        groups[id, default: []].append(item)
      }
      cache = next
      for (id, items) in groups {
        let sorted = items.sorted {
          $0.revision == $1.revision ? $0.updated > $1.updated : $0.revision > $1.revision
        }
        let first = sorted[0]
        result.rows[id] = first
        if first.kind.finance
          && sorted.dropFirst().contains(where: { $0.revision == first.revision && $0 != first })
        {
          result.conflicts[id] = sorted.filter { $0.revision == first.revision }
        }
      }
      return result
    }
  }
  func file(_ id: UUID) async throws -> Data {
    try await context.perform { [self] in
      guard let data = try objects("Asset", [id]).first?.value(forKey: "bytes") as? Data else {
        throw Problem("Ek dosya bulunamadı.")
      }
      return data
    }
  }
  func write(_ edits: [Entry], purge: Set<UUID> = [], files: [UUID: Data] = [:]) async throws {
    try await context.perform { [self] in
      context.reset()
      defer { context.reset() }
      let ids = Set(edits.map(\.id))
      guard ids.count == edits.count, ids.isDisjoint(with: purge),
        try objects("Tombstone", ids).isEmpty
      else { throw Problem("Yinelenen veya kalıcı silinmiş kayıt.") }
      func create(_ type: String, _ id: UUID) -> NSManagedObject {
        let row = NSEntityDescription.insertNewObject(forEntityName: type, into: context)
        row.setValue(id, forKey: "uid")
        return row
      }
      var existing = Dictionary(
        grouping: try objects("Record", ids.union(purge).union(edits.compactMap(\.parent)))
      ) { $0.value(forKey: "uid") as? UUID }
      var assets = Dictionary(grouping: try objects("Asset", Set(edits.compactMap(\.attachment)))) {
        $0.value(forKey: "uid") as? UUID
      }
      for (id, data) in files where assets[id] == nil {
        let row = create("Asset", id)
        row.setValue(data, forKey: "bytes")
        assets[id] = [row]
      }
      var orphanCandidates = Set<NSManagedObject>()
      for id in purge {
        create("Tombstone", id).setValue(Date(), forKey: "removed")
        for row in existing[id] ?? [] {
          if let asset = row.value(forKey: "asset") as? NSManagedObject {
            orphanCandidates.insert(asset)
          }
          context.delete(row)
        }
      }
      for var e in edits {
        try e.validate()
        let old = existing[e.id] ?? []
        let version =
          old.compactMap { ($0.value(forKey: "revision") as? NSNumber)?.intValue }.max() ?? 0
        guard e.revision == version else {
          throw Problem("Kayıt değişti. Güncel sürümü yeniden açın.")
        }
        e.revision += 1
        e.updated = Date()
        // Distinct physical rows retain concurrent finance variants until explicit resolution.
        let row = e.kind.finance ? create("Record", e.id) : old.first ?? create("Record", e.id)
        for prior in old where prior != row {
          if let asset = prior.value(forKey: "asset") as? NSManagedObject {
            orphanCandidates.insert(asset)
          }
          if let children = prior.value(forKey: "children") as? Set<NSManagedObject> {
            for child in children { child.setValue(row, forKey: "parentRecord") }
          }
          context.delete(prior)
        }
        row.setValue(try RecordCodec.encode(e), forKey: "body")
        row.setValue(e.kind.rawValue, forKey: "kind")
        row.setValue(UUID(), forKey: "stamp")
        row.setValue(e.updated, forKey: "changed")
        row.setValue(e.revision, forKey: "revision")
        if let asset = row.value(forKey: "asset") as? NSManagedObject,
          asset.value(forKey: "uid") as? UUID != e.attachment
        {
          orphanCandidates.insert(asset)
        }
        row.setValue(e.attachment.flatMap { assets[$0]?.first }, forKey: "asset")
        existing[e.id] = [row]
      }
      for e in edits {
        existing[e.id]?.first?.setValue(
          e.parent.flatMap { existing[$0]?.first }, forKey: "parentRecord")
      }
      context.processPendingChanges()
      for asset in orphanCandidates where (asset.value(forKey: "owners") as? NSSet)?.count == 0 {
        context.delete(asset)
      }
      try context.save()
    }
  }
}
