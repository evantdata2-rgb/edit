import AppKit

/// Standard FCPXML pasteboard representation; the user initiates every transfer.
final class DraftDragView: NSView, NSDraggingSource {
    var xml = "" { didSet { needsDisplay = true; toolTip = xml.isEmpty ? "Prepare a valid draft first" : "Drag to Final Cut Pro" } }
    override func draw(_ dirtyRect: NSRect) {
        NSColor(red:0.12,green:0.17,blue:0.21,alpha:1).setFill(); NSBezierPath(rect: bounds).fill()
        let rect = bounds.insetBy(dx:12,dy:7)
        (xml.isEmpty ? NSColor.gray : NSColor(red:0.48,green:0.88,blue:0.77,alpha:1)).setStroke()
        let path = NSBezierPath(roundedRect:rect,xRadius:7,yRadius:7);path.lineWidth = 1;path.stroke()
        let label = xml.isEmpty ? "Prepare a draft to enable drag-and-drop" : "⠿   Drag editable FCPXML to Final Cut Pro"
        let attr:[NSAttributedString.Key:Any] = [.font:NSFont.systemFont(ofSize:12,weight:.semibold), .foregroundColor:NSColor.white]
        let size = (label as NSString).size(withAttributes:attr)
        (label as NSString).draw(at:NSPoint(x:(bounds.width-size.width)/2, y:(bounds.height-size.height)/2),withAttributes:attr)
    }
    override func mouseDown(with event: NSEvent) { /* Drag starts only after pointer movement. */ }
    override func mouseDragged(with event: NSEvent) {
        guard !xml.isEmpty else {return}
        let pasteboard = NSPasteboardItem()
        guard let data = xml.data(using:.utf8) else {return}
        pasteboard.setData(data,forType:.init("com.apple.finalcutpro.xml.v1-11"))
        pasteboard.setData(data,forType:.init("com.apple.finalcutpro.xml"))
        let item = NSDraggingItem(pasteboardWriter:pasteboard)
        let image = NSImage(size:NSSize(width:200,height:36),flipped:false) { rect in
            NSColor(red:0.13,green:0.37,blue:0.34,alpha:1).setFill();NSBezierPath(roundedRect:rect,xRadius:7,yRadius:7).fill()
            ("HIJLAN · Editable draft" as NSString).draw(at:NSPoint(x:13,y:10),withAttributes:[.foregroundColor:NSColor.white,.font:NSFont.systemFont(ofSize:12,weight:.semibold)])
            return true
        }
        let p = convert(event.locationInWindow,from:nil)
        item.setDraggingFrame(NSRect(x:p.x-100,y:p.y-18,width:200,height:36),contents:image)
        beginDraggingSession(with:[item],event:event,source:self)
    }
    func draggingSession(_ session:NSDraggingSession,sourceOperationMaskFor context:NSDraggingContext)->NSDragOperation { .copy }
}
