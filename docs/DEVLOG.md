# 開發日誌

## 2026-12-16 · M01｜2.5D 戰鬥原型與核心架構 · v0.1.0

- 完成三區三波的 3D 地窖與固定角度視角。鍵鼠與觸控共用四種技能。支援傷害回饋、掉落、自動拾取、死亡重開與清場。
- 以共用流向網格、分頻 AI、鄰近格查詢、物件池、靜態批次和蒙皮網格合併處理密集敵群。加入可重現的 25／50／100 隻壓力場景及高低畫質。
- Godot 4.7.2 headless 載入、47 項專案回歸、Web Release 匯出通過。Chrome 159 的桌面視窗執行滑鼠和鍵盤技能、死亡與重開。844×390 觸控模擬實測雙指操作、技能拖曳瞄準與點按施放。
- 路徑主要在 `game/`，素材和授權在 `assets/`、`ASSET_CREDITS.md`。
- GitHub Pages 自動工作流程準備就緒，網站需先啟用 GitHub Actions 作為發布來源。Notion 專案頁仍待提供。
- iPhone Safari 真機 FPS、溫度及長時間遊玩待驗證。GPU 耗時目前無讀值。

### 844×390 橫向 Web 負載

Chrome 159／Linux、ANGLE SwiftShader 軟體渲染、裝置比例 1。每組跳過開始兩秒，取六段約一秒的實際時間樣本。敵人照常移動與攻擊，玩家在壓力模式維持生命。Draw Calls 為該組最後觀測值。

| 活躍敵人 | 畫質 | FPS 範圍 | Draw Calls |
| --- | --- | --- | --- |
| 25 | 高 | 5.2–5.9 | 258 |
| 50 | 高 | 4.9–5.4 | 364 |
| 100 | 高 | 3.3–4.1 | 601 |
| 100 | 低 | 3.0–6.8 | 561 |

同一 Web 檔案在桌面與手機尺寸均以普通 HTTP 載入成功。橫直轉向提示通過檢查。上述數據限 SwiftShader 測試環境，尚無 iPhone 真機數據可判斷 30 FPS 目標。

### GitHub Actions 驗證

- 程式候選版 [d2b570d](https://github.com/Lucypigr/Popo-2026-6.2/commit/d2b570dbcc189582c6d2d86ea3c9e02cc462ebea) 的 [Godot Web 工作流程](https://github.com/Lucypigr/Popo-2026-6.2/actions/runs/49652600887) 通過 47 項回歸、Web 匯出與成品上傳。
- 同一次流程的 Pages 部署回傳 404，GitHub 日誌指出需啟用 Pages。
- 2026-12-16 啟用 Pages 後，重跑部署工作成功。[正式站](https://lucypigr.github.io/Popo-2026-6.2/) 的 `version.txt` 回傳 `d2b570dbcc189582c6d2d86ea3c9e02cc462ebea`。首頁、JavaScript、WASM、PCK 均回傳 HTTP 200。使用正式站下載的檔案驗證橫向觸控入口，第一波正常載入 12 隻敵人。
