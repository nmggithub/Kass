import Darwin.POSIX
import Foundation

extension BSD.FSCommonAttributes: BSD.FSParseableAttribute {
    public func parse(from pointer: inout UnsafeRawPointer) -> Any {
        switch self {
        case .name: pointer.getAttributeReference().parse(withParser: .string)
        case .deviceID: pointer.parseAttribute(as: dev_t.self)
        case .filesystemID: pointer.parseAttribute(as: fsid_t.self)
        case .objectType: pointer.parseAttribute(as: fsobj_type_t.self)
        case .objectTag: pointer.parseAttribute(as: fsobj_tag_t.self)
        case .objectID: pointer.parseAttribute(as: fsobj_id_t.self)
        case .objectPermanentID: pointer.parseAttribute(as: fsobj_id_t.self)
        case .parentObjectID: pointer.parseAttribute(as: fsobj_id_t.self)
        case .textEncoding: pointer.parseAttribute(as: text_encoding_t.self)
        case .creationTime: pointer.parseAttribute(as: timespec.self)
        case .modificationTime: pointer.parseAttribute(as: timespec.self)
        case .changeTime: pointer.parseAttribute(as: timespec.self)
        case .accessTime: pointer.parseAttribute(as: timespec.self)
        case .backupTime: pointer.parseAttribute(as: timespec.self)
        case .finderInfo:
            // The Finder info is 32 bytes of inline data, not an attribute reference.
            {
                defer { pointer += 32 }
                return Data(bytes: pointer, count: 32)
            }()
        case .ownerID: pointer.parseAttribute(as: uid_t.self)
        case .groupID: pointer.parseAttribute(as: gid_t.self)
        case .accessMask: pointer.parseAttribute(as: UInt32.self)
        case .flags: pointer.parseAttribute(as: UInt32.self)
        case .generationCount: pointer.parseAttribute(as: UInt32.self)
        case .documentID: pointer.parseAttribute(as: UInt32.self)
        case .userAccess: pointer.parseAttribute(as: UInt32.self)
        case .extendedSecurity: pointer.getAttributeReference().data
        case .ownerUUID: pointer.parseAttribute(as: guid_t.self)
        case .groupUUID: pointer.parseAttribute(as: guid_t.self)
        case .fileID: pointer.parseAttribute(as: UInt64.self)
        case .parentID: pointer.parseAttribute(as: UInt64.self)
        case .fullPath: pointer.getAttributeReference().parse(withParser: .string)
        case .addedTime: pointer.parseAttribute(as: timespec.self)
        case .error: pointer.parseAttribute(as: UInt32.self)
        case .dataProtectionClass: pointer.parseAttribute(as: UInt32.self)
        case .returnedAttributes: fatalError("This should not be parsed")
        default: fatalError("Unsupported common attribute: \(self)")
        }
    }
}
