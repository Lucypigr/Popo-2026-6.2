# 素材來源

| 使用位置 | 素材與來源 | 授權與處理 |
| --- | --- | --- |
| 地下城石牆與門拱 | Kenney《Modular Dungeon Kit》2.0，取自 [OpenGameArt 上的 Kenney 套件](https://opengameart.org/content/modular-dungeon-kit)，[原始產品頁](https://kenney.nl/assets/modular-dungeon-kit) | CC0。匯入兩個 GLB 和共用色票，依牆面和門拱調整長寬及高度 |
| 主角 | Kay Lousberg《[KayKit Character Pack: Adventurers](https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0)》Knight | CC0。保留單手武器、盔甲，取跑步、待機、攻擊與死亡動畫 |
| 近戰、遠程、重擊怪 | Kay Lousberg《[KayKit Character Pack: Skeletons](https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Skeletons-1.0)》Minion、Mage、Warrior | CC0。保留四段基礎動畫，合併可共用蒙皮材質的網格 |
| 中文介面 | Google／Adobe Noto Sans CJK TC、Noto Serif CJK TC | SIL OFL 1.1。僅保留目前文字所需字形，授權見 `assets/fonts/OFL.txt` |
| 地磚、柱體、符文、特效與備用角色 | 專案程式內生成 | M01 原型美術 |

Quaternius 兩項來源的公開下載端回傳配額錯誤，M01 實際匯入 KayKit 的合法替代素材。M01 的第三方角色與場景為可操作原型美術，正式風格安排在 M14。`tools/fetch_m01_art.py` 僅讀取核對過 SHA-256 的封存與指定成員。可用 `--cache` 傳入三份來源 ZIP。
