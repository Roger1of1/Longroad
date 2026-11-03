import FigureRig
import Foundation

extension FigurePartArt {
    /// The bundled images as the Metal path's draw list sees them (`FigureMeshArt`, FigureRig): each part's own image rect and
    /// each attachment's (`imageRect(_:attachment:)`), for the images that loaded (`loaded`: `.part` and `.attachment` keys; nil,
    /// all of them). So the draw list picks a part's art by `drawnAttachment(_:available:)`'s rule: an attachment of that part
    /// with an image, else the part's own image, else nothing.
    static func meshArt(loaded: Set<FigureMeshArt.Image>? = nil, mesh: FigureMesh = .standard) -> FigureMeshArt {
        func has(_ image: FigureMeshArt.Image) -> Bool { loaded?.contains(image) ?? true }
        var parts: [FigurePart: RigRect] = [:]
        for part in FigurePart.allCases where has(.part(part)) {
            parts[part] = imageRect(part)
        }
        var attachments: [String: FigureMeshArt.Attachment] = [:]
        for key in attachmentKeys where has(.attachment(key)) {
            guard let attachment = attachment(key) else { continue }
            attachments[key] = FigureMeshArt.Attachment(part: attachment.part, rect: imageRect(attachment.part, attachment: key))
        }
        return FigureMeshArt(mesh: mesh, parts: parts, attachments: attachments)
    }
}
