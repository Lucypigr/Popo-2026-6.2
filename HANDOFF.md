# M04 交接

- 《餘燼地窖》v0.4.0 使用 Godot 4.7.2 stable、GDScript、Compatibility、手機橫向、GitHub Pages 單執行緒 Web。玩家在上方「裝備」或 I 開啟灰鐵裝備櫃，點道具比較、穿戴、卸下或確認丟棄。M03 寶石構築台和三組預設沿用。
- 裝備有五欄、10 基底、4 稀有度、22 三階詞綴與 3 傳奇。初次可選四件普通裝備。每波擊殺第 3 與第 8 隻會掉落裝備，走近拾取；第三波第 8 隻保底稀有。訓練、壓力模式無裝備掉落。
- 定義與詞綴區間在 `game/gear_catalog.gd`，擲點、持久化、裝備彙總在 `game/gear.gd`，行動端介面在 `game/gear_panel.gd`。透過 Dungeon → CombatStats 既有 `equipment` 修飾讀取裝備，資源上限提高不補充當前值。
- 裝備和寶石分別保存在 `user://equipment_v1.json` 與 `user://gem_builds_v1.json`。裝備有上一代備份，存檔驗證 ID、階級、稀有度、詞綴區間及槽位。沿用既有玩家模型；目前使用 30 格裝備櫃和走近拾取。
- Godot 76／109／93／71 項回歸通過，共 349 項。橫向 Chromium 及桌面完整回歸通過。GitHub Pages 正式站 SHA 為 `69ee0d3`，正式資源複驗火魂彈 45 → 53 且重整保留穿戴，詳見 docs/DEVLOG.md。iPhone 實機待驗證。尚未確認本專案 Notion 頁。
- 下一階段 M05：擴充掉寶表、背包、拾取與正式裝備－寶石介面。沿用 gear ID、槽位、三組寶石預設與兩份既有存檔 schema；可將目前的擊殺里程碑換成按敵人和區域組成的掉寶表。
