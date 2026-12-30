import Foundation

enum EnhanceMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case auto, concise, professional, analysis, coding

    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto: "自動"
        case .concise: "精簡"
        case .professional: "專業"
        case .analysis: "深度"
        case .coding: "程式"
        }
    }

    var summary: String {
        switch self {
        case .auto: "由 AI 判斷需要多少結構"
        case .concise: "保留原意，刪除冗餘文字"
        case .professional: "整理背景、目標、限制與輸出格式"
        case .analysis: "強化問題拆解、分析架構與驗證"
        case .coding: "整理功能、技術限制、驗收與錯誤處理"
        }
    }
}
