# M02 交接

- 版本 v0.2.0《餘燼地窖》。Godot 4.7.2 stable、GDScript、Compatibility、固定正交鏡頭、手機橫向及單執行緒 Web。
- 「進入地窖」保留三區三波、四個技能與原有觸控操作。新增屬性、資源、五系傷害、暴擊與防禦結算、六種異常以及圖示和音效。詳見 DESIGN.md、ASSET_CREDITS.md。
- 右上角「效能測試」保留 25／50／100 隻。面板的「戰鬥測試場」可調整角色／木樁屬性、測異常及看 DPS。測試時的資料隨這一局結束。
- M03 從 `game/combat.gd` 的 `set_cast_modifier`、`combat_event`、`request_trigger` 接手。技能 ID 與標籤在 `game/catalog.gd`。傷害與異常算法在 `game/damage_rules.gd` 及 `game/ailments.gd`。
- 完整回歸、效能、正式部署結果記在 docs/DEVLOG.md。iPhone Safari 實機效能與音效輸出仍待驗證。尚未找到對應 Notion 專案頁。 [正式遊戲](https://lucypigr.github.io/Popo-2026-6.2/)
