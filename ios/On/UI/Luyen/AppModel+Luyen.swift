import OnCore
import SwiftUI

extension AppModel {
    /// "Hỏi bot": về màn chat, mở hội thoại mới kèm bối cảnh dạng (và câu) đang xem.
    func askBot(ma: String, cauID: String? = nil, text: String) {
        withAnimation(Motion.smooth) { drawerOpen = false }
        path.removeAll()
        chat.newChat()
        chat.send(text, boiCanh: BoiCanh(ma: ma, cauId: cauID, cheDo: "dang"))
    }
}
