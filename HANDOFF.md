# M06 交接

- 《餘燼地窖》v0.6.0，Godot 4.7.2、Compatibility、橫向手機及單執行緒 Web。右上效能測試選難度並返回冒險；原 25／50／100 規格保留 M05 三種基準，開混合菁英後可測八種敵人。戰鬥測試場右側可選種、詞綴、難度及生成怪物。
- 八種怪物、八種菁英詞綴，普通一條、絕境最多兩條；新資料入口 `game/enemy_rules.gd`、`game/catalog.gd`，共用 AI `game/enemy_ai.gd`。召援單菁英 2 隻／全局 8 隻，不給戰利品、擊殺獎勵或保底。毒霧最多 12 區，警示池 24，既有戰鬥及寶石共用預算不變。
- `game/loot_table.gd` 保留 17 次稀有保底及第三波才能掉傳奇，加入敵種、難度、詞綴偏好。原 `equipment_v2.json`、`gem_builds_v2.json`、48 格與五裝備部位、20 顆寶石、三預設、待領及防重複領取皆不改 schema。
- Godot 六套 495 項完整回歸（81／109／93／71／62／79）通過；七套 Chromium Web 回歸全通過，含 M05 v2 存檔接續、怪物測試入口、觸控、寶石、背包及稀有掉落立即重整／單次領取。正式部署及效能實測見 docs/DEVLOG.md。四個 KayKit CC0 匯入模型及一個原創四足替代原型，授權見 ASSET_CREDITS.md；iPhone 真機效能尚待驗證。未找到名稱或 repository 對應的 Notion 專案頁。
- M07 從 `game/arena.gd` 共用流向與 `game/dungeon.gd` 生成關卡接續。保留怪物、寶石、裝備 ID 及 v2 save；Boss 完整機制留 M10。
- 正式 Pages v0.6.0 已核對為 [4e4725f](https://github.com/Lucypigr/Popo-2026-6.2/commit/4e4725fb14a61564dbab91dc44c759cb18916e04)， [CI #49832754504](https://github.com/Lucypigr/Popo-2026-6.2/actions/runs/49832754504) 驗證及部署成功；正式下載的 Web 匯出再次通過 M06 實戰測試場及 25 隻混合菁英入口。完整數據見 `docs/M06_PERF.json`。
