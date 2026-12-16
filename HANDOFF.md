# M05 交接

- 《餘燼地窖》v0.5.0 使用 Godot 4.7.2、Compatibility、橫向手機與單執行緒 Web。正常冒險走近拾取。上方「背包」或 I 有 48 格與五個裝備部位，可穿戴、比較、收藏、鎖定與回收。寶石收藏、構築台與待領共用管理入口。
- 加權表見 `game/loot_table.gd`，保底第 17 次，只有第三波可掉傳奇。新玩家有 6 顆起始寶石，其餘靠掉落；同種重複轉為 3 餘燼。測試場和壓力模式不掉正式獎勵。圖示來源看 ASSET_CREDITS.md。
- `game/gear.gd` 的 `equipment_v2.json` 保存裝備、收藏解鎖、餘燼及待領，`game/gems.gd` 的 `gem_builds_v2.json` 保存三組構築。瀏覽器重要資產先同步保存，再由 Godot 寫入備份；舊存檔及其備份保留，20 顆寶石與舊構築完整遷移。地面裝備與寶石先建立可恢復待領，單筆領取及退還驗收見 `tests/m05.gd`。
- 原 349 項及新增 62 項 Godot 檢查通過。GitHub Pages v0.5.0 對應 `d302d2d`。正式資源實測稀有掉落後立即重整可領取，第二次重整只保留一件。完整 Web 與效能結果見 docs/DEVLOG.md。iPhone 真機尚待驗證，未找到對應 Notion 專案頁。
- M06 從 `game/catalog.gd`、`game/dungeon.gd` 的 AI、rank 和首領／菁英掉寶權重接續。沿用既有技能和裝備 ID、五部位、三套預設及 v2 待領 schema。
