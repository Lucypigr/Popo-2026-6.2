# 素材來源

| 使用位置 | 素材與來源 | 授權與處理 |
| --- | --- | --- |
| 地下城石牆與門拱 | Kenney《Modular Dungeon Kit》2.0，取自 [OpenGameArt 上的 Kenney 套件](https://opengameart.org/content/modular-dungeon-kit)，[原始產品頁](https://kenney.nl/assets/modular-dungeon-kit) | CC0。匯入兩個 GLB 和共用色票，依牆面和門拱調整長寬及高度 |
| 主角 | Kay Lousberg《[KayKit Character Pack: Adventurers](https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0)》Knight | CC0。保留單手武器、盔甲，取跑步、待機、攻擊與死亡動畫 |
| 近戰、遠程、重擊怪 | Kay Lousberg《[KayKit Character Pack: Skeletons](https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Skeletons-1.0)》Minion、Mage、Warrior | CC0。保留四段基礎動畫，合併可共用蒙皮材質的網格 |
| 中文介面 | Google／Adobe Noto Sans CJK TC、Noto Serif CJK TC | SIL OFL 1.1。僅保留目前文字所需字形，授權見 `assets/fonts/OFL.txt` |
| 地磚、柱體、符文、特效與備用角色 | 專案程式內生成 | M01 原型美術 |

Quaternius 兩項來源的公開下載端回傳配額錯誤，M01 實際匯入 KayKit 的合法替代素材。M01 的第三方角色與場景為可操作原型美術，正式風格安排在 M14。`tools/fetch_m01_art.py` 僅讀取核對過 SHA-256 的封存與指定成員。可用 `--cache` 傳入三份來源 ZIP。

## M02 戰鬥素材

| 用途 | 製作者與上游檔名 | 來源及授權 |
| --- | --- | --- |
| 流血、冰緩、冰凍、感電、中毒 | Lorc：`bleeding-wound.svg`、`snowflake-1.svg`、`frozen-orb.svg`、`lightning-trio.svg`、`poison-bottle.svg` | [Game-icons.net](https://game-icons.net/about.html)，[CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) |
| 燃燒 | Carl Olsen：`flame.svg` | [Game-icons.net](https://game-icons.net/about.html)，CC BY 3.0 |
| 物理、冰霜、毒素傷害 | Lorc：`broadsword.svg`、`ice-cube.svg`、`fizzing-flask.svg` | [Game-icons.net](https://game-icons.net/about.html)，CC BY 3.0 |
| 火焰、閃電傷害 | Sbed：`fire.svg`、`electric.svg` | [Game-icons.net](https://game-icons.net/about.html)，CC BY 3.0 |
| 元素特效 | Kenney：`flare_01.png`、`magic_01.png`、`smoke_01.png`、`spark_01.png` | [Kenney Particle Pack 原作者在 OpenGameArt 的發布](https://opengameart.org/content/particle-pack-80-sprites)，CC0 |
| 命中、暴擊、格擋、施法 | Kenney：`hit-light.ogg`、`hit-heavy.ogg`、`shield.ogg`、`projectile.ogg` | [CC0 素材鏡像逐項清單](https://github.com/blancmathis/Super_Bash_Folds/blob/1028a3b739ef54efdcbe5a2ef0ad1714fe569c47/public/assets/audio/LICENSES.md)，[Kenney Impact Sounds](https://kenney.nl/assets/impact-sounds) 等來源 |

圖示來自 [Game-icons 上游固定版本](https://github.com/game-icons/icons/tree/82d948812bfe3f269ef8f731dcdb07b08160edc4)，移除底色並調整匯入尺寸。遊戲即時套色。粒子原檔保留，遊戲內調整尺寸、顏色和生命週期。Kenney 音效直連回傳 403，改用保留 CC0 署名的鏡像 OGG，未重新編碼。聲音在遊戲內調整音量，最多同時播放六路。M02 使用的素材皆屬原型美術。`tools/fetch_m02_art.py` 以固定版本、大小上限及 SHA-256 驗證必要檔案。

## M03 寶石與技能素材

- 20 件獨立寶石圖示：Lorc，[Game-icons.net](https://game-icons.net/about.html)，[CC BY 3.0](https://creativecommons.org/licenses/by/3.0/)，上游固定版本 `82d948812bfe3f269ef8f731dcdb07b08160edc4`。各寶石 ID、原始上游檔名、Git blob SHA、SHA-256 見 `tools/m03_icon_sources.json`；`tools/fetch_m03_art.py` 核對後移除背景並調整視圖，遊戲即時套色。沿用 M02 的圖示授權文字。
- 五種新技能施法音效：專案原創合成 WAV，不含第三方取樣；由 `tools/make_m03_audio.py` 可重現。沿用原有六路音效池及 Kenney 命中音。
- 腐蝕矛使用既有錐體網格；裂地擊使用地裂／震波、灰燼領域使用定點火焰環與 Kenney 火焰粒子、旋刃風暴使用跟隨玩家的旋轉斬線、寒霜新星使用徑向晶芒。沿用既有 KayKit 角色動畫與 Kenney 粒子，均由固定物件池呈現。
- Noto Sans CJK TC／Noto Serif CJK TC（SIL OFL 1.1）重新依 M03 介面文字擴充字形子集。


## M04 裝備素材

- 10 件裝備剪影及地面裝備提示為專案原創。剪影由 `game/gear_panel.gd` 繪製，地上掉落沿用共用網格並套用各稀有度色。
- Noto Sans CJK TC Regular／Noto Serif CJK TC Regular（SIL OFL 1.1）延續原字型，保留原碼位並增加裝備介面所需字形。


## M05 戰利品素材

- 十件裝備圖示來自 Lorc 與 Delapouite 的 [Game-icons.net](https://game-icons.net/about.html)，採 [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) 授權。固定 [上游版本](https://github.com/game-icons/icons/tree/82d948812bfe3f269ef8f731dcdb07b08160edc4) 與每項原作者、路徑、Git blob、上游及匯入後 SHA-256 見 `tools/m05_icon_sources.json`。移除底色、設定匯入尺寸及遊戲內套色。已在背包與地面標示引用。
- 四種稀有度外框、地面掉落模型及光柱由專案生成，沿用既有共用網格與材質。主角的 KayKit 模型延續 M04。
- 拾取、稀有、傳奇三段提示音由 `tools/make_m05_audio.py` 原創合成，無第三方取樣，使用既有六路聲音池。M03 寶石圖示沿用其授權。
- Noto Sans CJK TC／Noto Serif CJK TC 延續 SIL OFL 1.1，加入本次介面字形。

## M06 怪物與菁英素材

- 新增四個實際匯入的 KayKit CC0 GLB：[Skeletons](https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Skeletons-1.0) 的 Skeleton Rogue（骸骨弓手，原創短弓），[Adventurers](https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0) 的 Knight（不死盾衛，長方盾與單手劍裝配）、Mage（破鐘術士，法杖）與 Rogue Hooded（裂影刺客，雙匕首）。原作者 Kay Lousberg，CC0，沿用已存授權檔。上游封存經 M01 同一 SHA-256、大小及成員檢查；原始成員、處理後模型雜湊、每個模型五段 Idle／Run／Attack／Hit／Death 做法見 `tools/m06_model_sources.json` 與 `tools/fetch_m06_art.py`。
- 墓穴毒獸為專案原創四足低多邊形造型（毒囊、顎、四條腿、獠牙），有專屬 Idle／Run／Attack／Hit／Death 程序動畫；不是既有模型換色。Quaternius [Ultimate Monsters](https://quaternius.com/packs/ultimatemonsters.html) 的 CC0 上游導向 Google Drive 資料夾，未取得可確定單一成員與雜湊的下載，未引入任何 Quaternius 檔案。四個 KayKit 角色及毒獸為 M06 可玩原型素材，M14 仍可替換為正式美術。
- 八個詞綴 SVG 圖示、警示線／固定區域及毒霧模型、三種警示／鐘聲／突進 WAV 皆為專案原創（圖示與合成音效可由 `tools/make_m06_media.py` 重建）。原 Kenney 命中音效、既有六路聲音池沿用。
- Noto Sans／Serif CJK TC（SIL OFL 1.1）保留原有字形並納入 M06 介面。

## M07 地下城素材

- Kay Lousberg，[KayKit Dungeon Remastered 1.0](https://github.com/KayKit-Game-Assets/KayKit-Dungeon-Remastered-1.0)，固定上游 commit `b0ca9bd96a8072ab36a3a5464f00ed1e06a16d07`；CC0（`assets/m07/LICENSE.txt`）。13 種實際引用的 GLB：寶箱、柱、火炬、拱壁、石磚、岩屑地板、岩石碎塊、破壁、裝飾柱、燭台、鑰匙、木桶、階梯。逐項上游 Git blob、大小、SHA-256、匯入後 SHA-256 及共享 atlas SHA-256 見 `tools/m07_model_sources.json`，`tools/fetch_m07_art.py` 可重建。只下載指定模型與授權，去除各 GLB 重複內嵌的同一張圖集，改引用 `assets/m07/dungeon_texture.png`。模型依碰撞格正規化比例、場景分區及地面批次，不增加即時光源。
- 石棺、墓碑、祭壇、晶礦、石筍與低矮邊牆為專案原創低多邊形組合幾何；並非上游 KayKit 模型。Kenney Modular Dungeon 來源仍沿用 M01 授權；Modular Cave Kit 直接頁面未取得可核對的下載，腐晶深窟以 KayKit 岩屑／破壁與原創晶礦、石筍替代，不宣稱已匯入 Kenney Cave Kit。M14 可再升級正式場景美術。
- Noto Sans／Serif CJK TC（SIL OFL 1.1）用 TC 原字型保留既有碼位並新增探索介面所需字形。

## M08 技能與寶石擴充

- 新增 50 個個別 Game-icons.net SVG（22 主動、28 輔助），CC BY 3.0；固定上游 [82d9488](https://github.com/game-icons/icons/tree/82d948812bfe3f269ef8f731dcdb07b08160edc4)。每個實際使用的作者（來源路徑首段）、檔名、Git blob SHA-1、原始 SHA-256 見 `tools/m08_icon_sources.json`；`tools/fetch_m08_art.py` 驗證大小和雜湊後重建。去黑底並標準化 128×128，保留原畫輪廓。授權及作者資訊與 M03 相同管理。
- 22 個原創確定性合成施放 WAV，`tools/make_m08_audio.py` 可重建，無第三方取樣；沿用六路音效池及 Kenney 命中音效／粒子。召喚盟友沿用已匯入 KayKit CC0 骸兵、骨弓手與盾衛模型、移動／待機／攻擊動畫；加青色地環及頂部盟友標記，不另下載重複 GLB。
- 陷阱三款（交叉震板、冰晶、毒囊）、圖騰三款（火焰核柱、雷晶尖碑、庇護盾碑）為專案原創幾何，使用共享網格與材質、啟用脈衝及現有範圍效果池。召喚模型與部署物仍是可玩低多邊形原型，M14 再精修。所有 50 個圖示、22 WAV 已實際匯入並由 HUD／戰鬥引用。
- Noto Sans／Serif CJK TC（SIL OFL 1.1）保留原字碼並加入新寶石與試玩 UI 字形。

## M08.1 美術與渲染升級

所有新增原始輸入（11 個下載檔）、確切 URL、大小、SHA-256、zip 內選定成員及 57 個運行檔雜湊見 `tools/m081_sources.json`；`python tools/fetch_m081_art.py --fetch --cache <cache>` 可驗證已固定的來源，`--rebuild-png-and-graves` 可重建 PNG 與墓園 GLB（已在獨立目錄逐檔核對成功）。只使用選取的資料檔，未執行第三方素材庫內的程式。

- **Kenney，Graveyard Kit 5.0，CC0**：[來源](https://opengameart.org/content/graveyard-kit)，原始 `kenney_graveyard-kit_5.0.zip`，授權 `assets/m081/graveyard-LICENSE.txt`。14 個 GLB（棺、碑、祭壇、矮牆、火盆、尖碑、柱、甕、墓框、十字碑、燈、岩石、墓門、骸骨靶）；共用一張 `grave_colormap.png`，僅變更圖集 URI。實際引用於經典場景、三大地窖、三陷阱三圖騰、練習靶。
- **br-n518，Spider 2，CC0**：[來源](https://opengameart.org/content/spider-2)，`spider_1.blend`。匯入真正八足有骨架模型與原 IDLE／WALK／ATTACK；原圖檔缺少而改用專案原創三種甲殼材質，另製作 HIT／DEATH 動畫。Blender 4.3.2 以 `--disable-autoexec` 開啟，執行本專案 `tools/m081_convert_spider.py`；輸出 `grave_beast.glb` 實際替換毒獸，不是換色程序模型。未匯入 Quaternius 未可核對的壓縮檔。
- **agdg reject，Low Poly Cave Assets，CC0**：[來源](https://opengameart.org/content/low-poly-cave-assets)，三個 OBJ 與 `texture_15.png`，以專案 `tools/m081_convert_cave.py` 轉換，`tools/m081_pack_models.py <cache>` 去除重複內嵌貼圖及設定實際 PBR tint，整理為三個 GLB（`stalagmite`、`cave_column`、`crystal`）共用 `cave_colormap.png`。晶礦採真實第二款石筍網格與專案修改材質，並非獨立原生晶礦造型；後續仍可替換。
- **Kay Lousberg，KayKit Adventurers 1.0，CC0**：[固定上游 672074b](https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0/tree/672074b73ba276876a19e8816ecdc5241817ab47)。取 `crossbow_1handed.gltf`、BIN 與同版 `rogue_texture.png`，Git blob 與 SHA-256 均核對，以 `tools/m081_pack_models.py` 合併為 `crossbow.glb`／`crossbow_texture.png` 並安裝於弓手的手骨，取代原創短弓幾何。
- **Kenney，Particle Pack，CC0**：[官方頁面](https://kenney.nl/assets/particle-pack)，沿用 M02 原始固定 zip 雜湊，28 張 256px 以下平滑粒子遮罩（斬擊、煙霧、火、火花、軌跡、法陣）。將原黑背景亮度轉為透明 alpha，保留輪廓；遊戲依屬性套色，保留線性過濾。
- **rubberduck，25 special effects rendered with Blender，CC0**：[來源](https://opengameart.org/content/25-special-effects-rendered-with-blender)，`blender-volumetric-particles-effects.zip`，六組八格 atlas（火、霜、毒霧、火柱、法環、震波）。每一原始 PNG 成員及雜湊都已記錄，只取特效圖像，不執行 Blender 預設檔；512×256 圖集，以 128px atlas frame 共用物件池。
- 70 顆寶石及十件裝備已使用非像素 Game-icons SVG（CC BY 3.0，M03/M05/M08 作者與版本紀錄沿用），不重新下載；地面掉寶改引用相同圖示的 billboard 及透明稀有光柱。主角、其餘七怪物、三盟友維持 M01/M06 已有 CC0 rig 模型及動畫。模型與貼圖分層縮放、低畫質保留合格透明粒子。三個新增場景圖集啟用 mipmaps；特效 atlas 不生成 mipmap 以避免跨格滲色。


## M08.2 開發分支試驗素材（尚未發布）
參見 `docs/M082_PILOT.md` 與 `assets/m082/manifest.json`：Viktor Hahn（CC BY 4.0，原始署名及授權見 `assets/m082/LICENSE-spell.txt`）、Unity Labs（CC0）、MAGICAL X SPIRAL（CC0）、MetaShinryu（CC0）。只納入選定原始影格經裁切、縮放、取樣及 WebP packing 的八組圖集。插件及 Binbun 尚未納入遊戲。
