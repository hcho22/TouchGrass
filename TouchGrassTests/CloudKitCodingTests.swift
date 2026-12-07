import CloudKit
import Foundation
import Testing
@testable import TouchGrass

/// Conversion between Touch Grass's records and CloudKit's, which needs no iCloud account to check (M2-T2).
@Suite("CloudKit record coding")
struct CloudKitCodingTests {
    let zone = CloudKitTransport.zoneID

    @Test func everyFieldSurvivesTheRoundTrip() throws {
        let id = CloudRecordID(.walk, UUID())
        let start = Date(timeIntervalSince1970: 1_796_126_400)
        let record = CloudRecord(id: id, fields: [
            CloudField.startTime: .date(start),
            CloudField.startDate: .string("2026-12-01"),
            CloudField.walkingSeconds: .double(612.5),
            CloudField.isHonourWalk: .bool(true),
            CloudField.formatVersion: .int(1),
        ])
        let ckRecord = CloudKitRecordCoding.ckRecord(from: record, zoneID: zone)
        #expect(ckRecord.recordType == "Walk")
        #expect(ckRecord.recordID.recordName == id.recordName)
        #expect(ckRecord.recordID.zoneID == zone)

        let back = try #require(CloudKitRecordCoding.cloudRecord(from: ckRecord))
        #expect(back.id == id)
        #expect(back.fields[CloudField.startTime]?.date == start)
        #expect(back.fields[CloudField.startDate]?.string == "2026-12-01")
        #expect(back.fields[CloudField.walkingSeconds]?.double == 612.5)
        #expect(back.fields[CloudField.isHonourWalk]?.bool == true) // stored as a number in CloudKit
        #expect(back.fields[CloudField.formatVersion]?.int == 1)
        #expect(back.systemFields != nil)
    }

    @Test func aSavedRecordIsRebuiltFromItsSystemFields() throws {
        let id = CloudRecordID(.sighting, UUID())
        let original = CKRecord(recordType: "Sighting", recordID: CKRecord.ID(recordName: id.recordName, zoneID: zone))
        let systemFields = CloudKitRecordCoding.systemFields(of: original)
        // An edit sends only the fields it sets, on top of the server version it is based on.
        let edit = CloudRecord(id: id, fields: [CloudField.lookalike: .string("grumpy penguin")], systemFields: systemFields)
        let ckRecord = CloudKitRecordCoding.ckRecord(from: edit, zoneID: zone)
        #expect(ckRecord.recordID == original.recordID)
        #expect(ckRecord.recordType == "Sighting")
        #expect(ckRecord.changedKeys() == [CloudField.lookalike])
    }

    @Test func onlyAPhotoRecordCarriesAnAsset() throws {
        let photo = FileManager.default.temporaryDirectory.appending(path: "coding-\(UUID().uuidString).jpg")
        try samplePhotoData().write(to: photo)
        defer { try? FileManager.default.removeItem(at: photo) }
        let id = CloudRecordID(.sightingPhoto, UUID())
        let ckRecord = CloudKitRecordCoding.ckRecord(from: CloudRecord(id: id, asset: photo), zoneID: zone)
        #expect((ckRecord[CloudField.photo] as? CKAsset)?.fileURL == photo)
        #expect(CloudKitRecordCoding.cloudRecord(from: ckRecord)?.asset == photo)
        #expect(CloudKitRecordCoding.cloudRecord(from: ckRecord, includingAsset: false)?.asset == nil)
    }

    @Test func recordsThatAreNotTouchGrassRecordsAreIgnored() {
        let stranger = CKRecord(recordType: "Note", recordID: CKRecord.ID(recordName: "Note.\(UUID().uuidString)", zoneID: zone))
        #expect(CloudKitRecordCoding.cloudRecord(from: stranger) == nil)
        let mismatched = CKRecord(recordType: "Plant", recordID: CKRecord.ID(recordName: "Walk.\(UUID().uuidString)", zoneID: zone))
        #expect(CloudKitRecordCoding.cloudRecord(from: mismatched) == nil)
    }
}
