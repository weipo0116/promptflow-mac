# Prompt Enhancer

macOS 原生的提示詞優化工具。按 ⌥Space 叫出，輸入想法，按 Enter 就得到清楚、可直接使用的提示詞。

需要 macOS 26 以上，以及一把 [Gemini API Key](https://aistudio.google.com/apikey)。

## 安裝

需要 Xcode 26 以上。

```bash
git clone https://github.com/weipo0116/promptflow-mac.git
cd promptflow-mac
scripts/install.sh
```

腳本會編譯 Release 版、放進「應用程式」並開啟。也可以用 Xcode 開 `PromptEnhancer.xcodeproj`，按 ⌘R 執行。

第一次開啟會出現設定視窗，貼上 API Key 即可使用。

### 沒有 Xcode

1. 登入 GitHub，在 [Actions](https://github.com/weipo0116/promptflow-mac/actions/workflows/build.yml) 開最新一次成功的編譯，下載最下方的 `Prompt Enhancer`。
2. 解壓縮後，把 App 拖進「應用程式」並打開。
3. App 沒有經過 Apple 公證，macOS 第一次會擋下。到「系統設定 → 隱私權與安全性」最下方按「強制打開」。

### 建議：用自己的 Apple ID 簽署

預設是臨時簽署，每次重新編譯後，macOS 會把它當成新的 App，要你重新授權「輔助使用」和鑰匙圈。用免費的 Apple ID 就能避免：

1. 在 Xcode 的 Settings → Accounts 登入 Apple ID。
2. 在專案的 Signing & Capabilities 選你的 Team，並記下 Team ID。
3. 執行 `TEAM_ID=你的TeamID scripts/install.sh`。

## 快捷鍵

| 按鍵 | 動作 |
| --- | --- |
| ⌥Space | 叫出或關閉（可在設定中更換） |
| ↩ | 優化 |
| ⇧↩ | 換行 |
| ⌘1 – ⌘5 | 自動、精簡、專業、深度、程式 |
| ⌘C | 複製結果（有選取文字時只複製選取部分） |
| ⌘D | 比較原文與結果 |
| ⌘R | 重新優化 |
| ⌘. | 停止 |
| ⌘Y | 歷史紀錄 |
| ⌘N | 清空重來 |
| ⌘, | 設定 |
| Tab | 在原文與結果之間切換 |
| Esc | 關閉 |

其他 App 也可能使用 ⌥Space。macOS 不提供查詢其他 App 快捷鍵的方法，如果沒有反應，請在設定中換一組。

## 隱私

- 輸入的文字只會傳到 Google Gemini，而且只在你按下 Enter、⌘R 或「優化剪貼簿內容」時傳送。每次請求都要求 Google 不保存互動紀錄（`store: false`）。
- 使用 Gemini 免費額度時，Google 可能用內容改進產品並由人工檢視。請勿輸入機密或個人資料。詳見 [Gemini API 條款](https://ai.google.dev/gemini-api/terms)。
- API Key 存在 macOS 鑰匙圈。
- 最近 20 筆紀錄存在 `~/Library/Application Support/Prompt Enhancer/history.json`，只有你的帳號能讀取。
- 「帶入選取的文字」預設關閉。開啟並授權後，只在你按下快捷鍵時讀取最前方 App 的選取文字，不讀取密碼欄位。部分 App 不提供選取內容，這時請先複製再貼上。

## 架構

```
PromptEnhancer/
├── Core/      提示詞規則、Gemini 格式、錯誤、歷史、比較、面板狀態（不依賴 AppKit）
├── System/    網路、鑰匙圈、全域快捷鍵、選取文字
├── Panel/     懸浮視窗與介面
├── Settings/  設定視窗
└── App/       啟動、選單列、偏好設定
```

沒有第三方套件。要新增 AI 供應商，實作 `AIProvider` 並加入 `ProviderCatalog`。

因為「帶入選取的文字」需要輔助使用權限，App 沒有啟用沙盒，所以不能上架 Mac App Store。

## 測試

```bash
xcodebuild test -project PromptEnhancer.xcodeproj -scheme PromptEnhancer -destination 'platform=macOS'
```

介面測試使用內建的示範回應，不需要 API Key。

## 致謝

優化模式與結果比較的概念參考了 [linshenkx/prompt-optimizer](https://github.com/linshenkx/prompt-optimizer)（AGPL-3.0）。本專案沒有使用它的程式碼或提示詞模板。
