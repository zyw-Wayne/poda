# Poda 随机 FM 在线音源 — 设计文档

> 日期：2026-08-05
> 状态：已与用户确认（方案 A；不实现封面）
> 关联文档：[indie-radio-player-logic.md](../../docs/indie-radio-player-logic.md)（雀乐电台逆向分析，位于工作区根 docs/）

---

## 1. 背景与目标

Poda 目前有两种音频播放方式：**白噪音**（`NoiseGenerator`，内置 5 种环境音）与**本地音乐**（`MusicPlayer`，文件夹随机播放）。两者互斥，休息时自动暂停、专注时自动恢复。

本功能新增第三种：**随机 FM（在线电台）**。用户可在设置中切换音乐音源为「本地音乐」或「在线电台」；在线模式下复用现有播放组件的交互（播放/暂停/切歌/音量/歌名显示），随机播放网络流，**不下载、不缓存、不落盘**，保持最低存储与内存占用。

## 2. 需求要点（用户原话提炼）

1. 新增第三种播放方式：随机 FM
2. 设置中可切换：本地音源 / 在线音源
3. 复用播放组件：歌名显示、播放控制等交互保持一致
4. 随机切歌
5. 在线音源：不下载、直接播放、不缓存；切歌后清空上一个的数据；零本地垃圾数据；最低存储与内存占比

## 3. 技术可行性验证（2026-08-05 实测）

| 项 | 结果 |
|----|------|
| `GET https://www.indie.cn/queyueapi/music/song/random/2` | ✅ 直接返回 `{"code":200,"message":"操作成功","data":[{song},...]}`，无需特殊 header |
| 歌曲对象字段 | `id / title / artist / album / src / pic / lrc / journalNo / songNo / haveCollect / duration` |
| `HEAD https://cdn2.indie.cn/indie/song/{songId}/00.mp3` | ✅ `HTTP/2 200`，`content-type: audio/mpeg`，支持 Range（206 分段） |
| 音频头字节 | `ff fb` = MP3 帧同步字，标准 MP3 流 |

结论：API 与 CDN 均可从 macOS 应用直接访问，无需代理或特殊鉴权。

## 4. 关键设计决策

### 4.1 实现方案：扩展 MusicPlayer 为双源（方案 A，用户已确认）

`MusicPlayer` 对外接口不变（`play / stop / skip / setVolume / isPlaying / currentSong / songCount`），内部按音源模式路由：

- 本地引擎：现有 `AVAudioPlayer` + 文件夹扫描（**完全保留**）
- 在线引擎：`URLSession` 拉取 + `AVPlayer` 流式 + 内存队列（新增）

**收益**：视图（`PomodoroView`）、引擎（`PomodoroEngine` 的白噪音互斥、休息暂停/恢复 `suspendAudio/restoreAudio`）**零改动**——它们只面向 `MusicPlayer` 现有接口，自动适用于当前音源。

### 4.2 零缓存级别：系统临时缓存 + 应用零持久化（用户已确认）

- 应用**不写任何文件**到持久目录；不保存歌单、URL、播放历史
- 歌曲列表只存**内存**（每次启动/切源重新拉取）
- 切歌用 `AVPlayer.replaceCurrentItem` 替换 item，旧 item 及其缓冲立即释放
- AVFoundation 底层可能产生的系统级临时缓存文件由系统自动清理

## 5. 架构设计

### 5.1 数据模型

```swift
/// 在线电台歌曲（仅解码所需字段；未使用字段不解析）
struct FMSong: Codable, Equatable {
    let title: String
    let artist: String
    let src: URL
}
```

### 5.2 在线引擎（MusicPlayer 内部私有子系统）

```
MusicPlayer（对外接口不变，按 useOnlineSource 路由）
├── LocalEngine（现有）：AVAudioPlayer + 扫描
└── OnlineEngine（新增，私有）
    ├── fetchBatch(count:) -> [FMSong]   // URLSession GET random/30 → 解码 → 打乱
    ├── queue: [FMSong]                  // 内存队列（待播）
    └── player: AVPlayer                 // 单 item 流式播放
```

**队列与切歌逻辑**：

- 当前播放曲**保留在队首**；`skip()` / 播完时队首出队 → 播下一首
- `play()`：队列为空则 `fetchBatch(30)` 并播放队首；队列非空（暂停后恢复）则从队首重建 item 续播——**不重新拉取**
- `skip()`：队首出队 → 播下一首；队列耗尽 → `fetchBatch(30)` 继续（无限播放）
- `stop()`：暂停并释放当前 item（**保留队列与队首**，供恢复续播）——语义与本地引擎"释放 AVAudioPlayer 但保留 songs 列表"对等
- 切源 / `reset`：额外清空队列（`clearOnlineState()`）
- 播完自动下一首：监听 `AVPlayerItemDidPlayToEndTime` 通知 → 同 `skip()`
- 单曲加载失败：监听 `AVPlayerItem.failedToPlayToEndTime` → 跳过该曲，播下一首
- API/网络失败（fetch 抛错）：停止播放，保持 `isPlaying = false`（与现有"文件夹不存在静默"风格一致，不弹窗）

**音量**：`player.volume = Float(sharedVolume)`，随现有共享滑块更新。

**currentSong**：在线模式返回 `"title - artist"` 字符串；本地模式保持文件名。视图现有 `Text(song.fileExtensionStripped)` 无需改动。

### 5.3 设置项与切换行为

`PomodoroSettings` 新增：

```swift
@AppStorage("useOnlineSource") var useOnlineSource = false
```

切换行为（`didSet`）：调用 `MusicPlayer.shared.stop()` 并清空队列/歌曲状态——切源时立即停止当前播放，由用户重新点播放开始新音源（可预期、无隐式播放）。

设置页「音频」区：新增一行音源切换（本地音乐 / 在线电台），置于「音乐文件夹」行上方；「音乐文件夹」行仅本地模式显示。

### 5.4 UI 变化（PomodoroView）

- 音乐按钮：本地模式 `songCount == 0 → pickFolder()` 分支，在线模式改为直接 `play()`（自动拉取首批）
- 其余（播放/暂停、切歌按钮、音量滑块、白噪音互斥）**零改动**

### 5.5 与现有机制的关系（自动复用，零改动）

| 机制 | 位置 | 在线模式下的行为 |
|------|------|------------------|
| 白噪音互斥 | `MusicPlayer.play()` 停 `NoiseGenerator` | 自动生效 |
| 音乐互斥白噪音 | `NoiseGenerator.play` 侧视图逻辑 | 自动生效 |
| 休息自动暂停/恢复 | `PomodoroEngine.suspendAudio/restoreAudio` | `MusicPlayer.stop()/play()` 自动作用于在线引擎；恢复时从队首重建 item 续播，不重新拉取 |
| 手动操作接管 | `MusicPlayer` + `engine.clearAudioRestoreState()` | 自动生效 |

## 6. 数据流时序（在线模式）

```
用户点播放（或切源后点播放）
  → MusicPlayer.play()（在线分支）
  → fetchBatch(30)：URLSession GET /queyueapi/music/song/random/30
      → {code:200, data:[...]} → 解码 FMSong → shuffle → 内存队列
  → replaceCurrentItem(队首.src) → AVPlayer 流式播放
  → currentSong = "title - artist" → 视图更新歌名
  → 播完（DidPlayToEndTime）或用户 skip
      → 队首出队，播下一首；队列空 → fetchBatch(30)
  → 用户暂停/休息自动暂停 → player.pause()（保留 item）
  → 恢复 → player.play()（同一 item 续播）
```

## 7. 错误处理

| 场景 | 行为 |
|------|------|
| 拉取 API 失败（无网络/超时/非 200） | 静默停止，`isPlaying=false`，不重试不弹窗 |
| 单曲加载失败 | 跳过该曲，自动播下一首 |
| 队列耗尽且重新拉取失败 | 静默停止 |
| 切源 | 停止播放 + 清空队列（含旧源状态） |

## 8. 零持久化保证（验收标准）

1. 应用不向 UserDefaults / Application Support / 任意文件写入歌曲数据或 URL
2. 歌曲队列仅存内存，进程退出即消失
3. 切歌 `replaceCurrentItem` 立即释放旧 item 缓冲
4. 重启应用后无任何残留（FM 状态不持久化，需重新点播放）

## 9. 测试计划

1. **队列纯逻辑测试**（新）：fetch 闭包可注入的队列管理器——play 拉取并播放队首、skip 顺序推进、播完自动下一首、队列耗尽触发补拉、单曲失败跳过、API 失败静默停止
2. **FMSong 解码测试**（新）：固定 JSON 样本 → 解码字段正确；缺字段容错
3. **现有 12 个测试**：不回归
4. 手工验证：真实 API 播放、切歌、休息自动暂停/恢复、切源行为、白噪音互斥

> 注：队列管理器设计为可注入 fetch 的独立类型（如 `FMRadioQueue`），以便单测不依赖网络；`MusicPlayer` 在线分支只做 AVPlayer 控制。

## 10. 明确不做（Scope 边界）

- ❌ 封面 `pic`：不下载不显示（用户已确认，避免图片下载与内存占用）
- ❌ 歌词 `lrc`：不实现
- ❌ 播放进度条 / 拖动 seek：在线模式与本地模式保持一致（仅歌名显示）
- ❌ 收藏、历史、播放模式切换（list_loop/random/single_loop）：不引入
- ❌ 音量记忆之外的状态持久化
- ⚠️ 合规：使用第三方站点公开 API，仅供个人使用；Poda 自身不缓存不转发任何内容

## 11. 改动文件清单（预估）

| 文件 | 改动 |
|------|------|
| `Sources/Shared/MusicPlayer.swift` | 双源路由 + 在线引擎（FMSong 解码、队列、AVPlayer） |
| `Sources/Shared/PomodoroSettings.swift` | 新增 `useOnlineSource` 设置 + 切源动作 |
| `Sources/Pomodoro/PomodoroView.swift` | 设置页音源切换行；音乐按钮在线分支；歌名显示适配 |
| `Sources/Shared/FMRadioQueue.swift`（新） | 可注入 fetch 的队列纯逻辑（可单测） |
| `Tests/PomodoroTests/FMRadioQueueTests.swift`（新） | 队列/解码测试 |
| `Tests/PomodoroTests/MusicPlayerTests.swift`（新，可选） | 双源路由冒烟测试 |

## 12. 验收标准

1. 设置可切换本地/在线音源，切换即停播且无残留
2. 在线模式随机播放 30 首批次，播完自动补拉，无限续播
3. 歌名以 "title - artist" 显示
4. 白噪音与在线音乐互斥；休息自动暂停、专注自动恢复
5. 不写任何歌曲数据到磁盘；重启无残留
6. 全部测试通过（新旧）
