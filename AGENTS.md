# 專案交接

- 《餘燼地窖》使用 Godot 4.7.2、GDScript、Compatibility 與單執行緒 Web 匯出。主要目標為手機橫向和 PC 網頁。
- 開工先讀 HANDOFF.md、PLAN.md 和本次功能直接涉及的程式。玩法設計見 DESIGN.md。
- 主場景是 game/dungeon.tscn。靜態技能與怪物資料在 game/catalog.gd，維持已發布 ID 穩定。
- 測試指令依 README.md。開發中先驗證受影響的入口，發布前跑完整專案回歸、匯出及瀏覽器操作。
- 素材需可核對上游來源與授權，新增時更新 ASSET_CREDITS.md。運行時素材放在 assets/。
- 實測結果記在 docs/DEVLOG.md，下一次銜接重點記在 HANDOFF.md。iPhone 真機與瀏覽器模擬分別記錄。
