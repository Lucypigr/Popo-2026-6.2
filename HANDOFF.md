# M01 交接

- 版本 v0.1.0，暫名《餘燼地窖》。Godot 4.7.2 stable、GDScript、Compatibility、固定正交鏡頭、單執行緒 Web。
- 從「進入地窖」開始三波戰鬥。PC 使用鍵鼠，手機橫向使用虛擬搖桿及四個技能鍵。三種敵人走位、預警、攻擊、死亡，支援掉落、拾取及重開。
- 從右上角「效能測試」選 25／50／100 隻實際敵人。「畫質」可關閉局部光源、降低特效與遠距動畫，並降低 3D 畫面解析比例。「返回冒險」重開正式波次。
- 本機匯入、Web Release 匯出及 47 項回歸檢查通過。桌面軟體渲染與 iPhone 尺寸、雙觸點操作已實測。精確效能讀值見 docs/DEVLOG.md。iPhone Safari 真機效能仍待驗證。
- GitHub Pages 已部署 v0.1.0。正式站 `version.txt` 核對為 `d2b570d`，部署和 Web 資源驗證均通過。尚未指定 Notion 專案頁。 [正式遊戲](https://lucypigr.github.io/Popo-2026-6.2/) · [部署紀錄](https://github.com/Lucypigr/Popo-2026-6.2/actions/runs/49652600887/attempts/2)
- M02 從 `game/catalog.gd`、`game/combat.gd` 與 `game/actor.gd` 開始，擴充攻防屬性、抗性、暴擊及異常狀態。M03 再加入寶石修飾及串連。保留既有 ID、事件順序、冷卻和觸控行為。
