import DataTransfer
import SwiftUI
import UniformTypeIdentifiers

/// Hülle, damit `.fileExporter` eine fertige Export-Datei speichern kann.
struct ExportDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.json, .commaSeparatedText]

    let file: ExportFile

    init(file: ExportFile) {
        self.file = file
    }

    init(configuration: ReadConfiguration) throws {
        let data = configuration.file.regularFileContents ?? Data()
        file = ExportFile(fileName: configuration.file.filename ?? "Gravity", data: data, kind: .json)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        let wrapper = FileWrapper(regularFileWithContents: file.data)
        wrapper.preferredFilename = file.fullFileName
        return wrapper
    }
}

extension ExportFile {
    var contentType: UTType {
        switch kind {
        case .json: .json
        case .csv: .commaSeparatedText
        }
    }

    var fullFileName: String {
        switch kind {
        case .json: "\(fileName).json"
        case .csv: "\(fileName).csv"
        }
    }
}
