# 卡片消息消息体实现规范

本文面向其它客户端开发者，说明当前卡片消息在网络消息体中的编码、发送、接收和降级行为。

## 1. 协议概览

卡片消息在外层仍是一条普通的 `BMXMessage`，消息类型固定为 `Text`。卡片内容不放在普通文本正文或 `attachment` 中，而是放在消息扩展字段 `ext` 中。

| 字段 | 当前卡片消息的值 |
| --- | --- |
| 消息类型 | `BMXMessage::ContentType::Text` |
| `content` | 固定为 `[无法展示的消息，请升级到最新版本]` |
| `attachment` | 不使用，卡片附件信息不放在此字段 |
| `ext` | JSON 字符串，根对象必须且只能有 `bmx_card_v1` 一个键 |
| `ext.bmx_card_v1` | 按展示顺序排列的卡片元素数组 |

`BMXMessage.extension` 是 SDK 对消息扩展的访问接口；在底层消息体中对应 `MessageBody.ext`。扩展字段是 JSON 编码后的字符串，不是将数组直接作为普通文本发送。

旧客户端不认识 `bmx_card_v1` 时会看到固定的兼容正文。新客户端应先按上述外层特征识别消息，再解析扩展字段。

## 2. 扩展字段结构

```json
{
  "bmx_card_v1": [
    { "id": "item-1", "type": "text", "text": "订单已发货" },
    {
      "id": "item-2",
      "type": "image",
      "url": "https://ratel.example/files/image-1",
      "name": "parcel.jpg",
      "mime": "image/jpeg",
      "size": 248301,
      "width": 1280,
      "height": 960,
      "sha256": "0123456789abcdef"
    },
    {
      "id": "item-3",
      "type": "voice",
      "url": "https://ratel.example/files/voice-1",
      "name": "voice.aac",
      "mime": "audio/aac",
      "size": 18320,
      "duration": 7
    },
    {
      "id": "item-4",
      "type": "video",
      "url": "https://ratel.example/files/video-1",
      "name": "clip.mp4",
      "mime": "video/mp4",
      "size": 1932840,
      "duration": 12,
      "width": 1920,
      "height": 1080,
      "thumbnailUrl": "https://ratel.example/files/video-1-thumb"
    },
    {
      "id": "item-5",
      "type": "file",
      "url": "https://ratel.example/files/report-1",
      "name": "report.pdf",
      "mime": "application/pdf",
      "size": 48210
    }
  ]
}
```

示例中的域名和资源地址仅用于说明字段形状。`url`、`thumbnailUrl` 应使用文件服务上传成功后返回的远端地址；客户端不得把本地文件路径写入扩展。

### 元素字段

所有元素都必须有唯一且非空的 `id` 和 `type`。数组顺序就是卡片中元素的顺序；文本与媒体可以任意交错。

| `type` | 必需字段 | 可选字段 / 说明 |
| --- | --- | --- |
| `text` | `id`, `type`, `text` | `text` 必须非空。文本元素不计入文件类元素数量。 |
| `image` | `id`, `type`, `url`, `name` | `mime`, `sha256`, `size`, `width`, `height`。当前编码器总会写 `size`、`width`、`height`，未知值可为 `0`。 |
| `voice` | `id`, `type`, `url`, `name` | `mime`, `sha256`, `size`, `duration`。当前编码器总会写 `size` 和 `duration`，未知时可为 `0`。 |
| `video` | `id`, `type`, `url`, `name` | `mime`, `sha256`, `size`, `duration`, `width`, `height`, `thumbnailUrl`。缩略图地址可缺省；当前编码器写出 `size`、`duration`、`width`、`height`。 |
| `file` | `id`, `type`, `url`, `name` | `mime`, `sha256`, `size`。当前编码器总会写 `size`，未知时可为 `0`。 |

`type` 在线路上使用小写字符串 `text`、`image`、`voice`、`video`、`file`；不要发送 SDK 内部枚举的数字值。解码器允许元素对象包含额外字段，客户端宜忽略不认识的元素字段；不认识的 `type` 不可按已知类型猜测解析。

### 数值单位

- `size`：文件字节数。
- `duration`：秒（整数）。当前 SDK 实现按秒读写；不要按毫秒解释或再除以 1000。
- `width`、`height`：像素。

当前实现将 `size`、`duration` 作为整数编码；尺寸接受 JSON 数值。跨端写入时建议尺寸也使用整数。

## 3. 校验与版本约束

- `bmx_card_v1` 必须映射到数组，数组不能为空。
- 根对象必须且只能包含 `bmx_card_v1`。多出根级键、缺少该键或其值不是数组，都视为无效卡片。
- 每个元素必须是对象，`id` 唯一且非空；`type` 必须是上述五种字符串之一。
- 文本元素的 `text` 必须非空；文件类元素的 `url`、`name` 必须非空。
- `image`、`voice`、`video`、`file` 合计最多 10 个；文本元素不计数。视频缩略图不是独立数组元素，不额外占用名额。
- 卡片消息正文必须保持固定兼容文本。不要把正文改成卡片 JSON，也不要把卡片包装成旧版 `<attachments>` XML 或 DivKit payload。
- 本规范未定义额外的总字节数上限；仍需遵守消息服务和文件服务自身的限制。

需要扩展协议时，应使用新的版本键（例如后续版本键），而不是改变 `bmx_card_v1` 已有字段含义。解析器遇到不支持的版本应安全降级。

## 4. 发送流程

1. 按用户编辑顺序构造元素，并为每个元素分配稳定且唯一的 `id`。
2. 校验数组非空、字段合法，且文件类元素总数不超过 10。
3. 对每个文件类元素上传对应媒体文件，取得远端 `url`；如有视频缩略图，也应先上传并取得 `thumbnailUrl`。
4. 所有文件上传成功后，构造 `bmx_card_v1` 扩展 JSON，并创建一条 `Text` 消息：正文使用固定兼容文本，卡片 JSON 写入 `ext`。
5. 发送该消息。

只要任一文件上传失败或取消，就应报告卡片发送失败，且不得发送部分卡片消息。不能把本地路径、临时缓存路径或设备 URI 写入 `url`/`thumbnailUrl`。已上传成功但最终消息发送失败的远端文件，可按文件服务策略清理或等待过期；此行为不改变消息协议。

## 5. 接收与展示流程

1. 先读取外层消息类型、兼容正文和扩展字段。只将 `Text` 类型且扩展字段中含合法 `bmx_card_v1` 的消息作为卡片解析。
2. 对卡片扩展做完整校验。结构错误、未知类型或不支持的版本应安全降级为普通文本消息，不要只展示部分解析成功的元素。
3. 按元素数组顺序展示文本与附件。对每个文件类元素下载 `url`；视频可按需下载 `thumbnailUrl`。
4. 等待本条消息的所有附件下载任务结束后，再向 UI 暴露已准备完成的卡片。下载成功与否不影响卡片整体展示。
5. 下载失败或取消的元素保留重试状态，并使用 SDK 默认占位图展示；不要因此丢弃整个卡片或改变元素顺序。

本地缓存路径、下载状态、重试状态等均属于接收端本地状态，不是网络协议字段，也不能回写进 `ext`。

## 6. 解析伪代码

```text
if message.contentType != Text:
    renderAsOrdinaryMessage(message)
    return

if message.content != "[无法展示的消息，请升级到最新版本]":
    renderAsOrdinaryMessage(message)
    return

root = parseJSON(message.ext)
if root is not object or keys(root) != {"bmx_card_v1"}:
    renderAsOrdinaryMessage(message)
    return

items = root["bmx_card_v1"]
if items is not a non-empty array or validateAll(items) fails:
    renderAsOrdinaryMessage(message)
    return

downloadAllFileItems(items)  // 等待所有任务 settled，失败项保留重试状态
renderCardInArrayOrder(items)
```

对于从 SDK 收到的已识别卡片消息，优先使用 SDK 的卡片识别、下载协调和重试接口，避免客户端自行重复下载造成状态不一致。伪代码仅描述跨端实现应保持的协议语义。

## 7. 互通检查清单

- 消息外层是 `Text`，正文严格等于固定兼容文本，扩展 JSON 位于 `ext`。
- `ext` 根对象只有 `bmx_card_v1` 一个键，且值是非空数组。
- 元素顺序、唯一 ID、字段类型和秒/字节/像素单位跨端一致。
- 混合文本、图片、语音、视频和文件时，所有文件类元素合计不超过 10。
- 发送端先上传全部文件，部分上传失败时不发送消息；线路数据里没有本地路径。
- 接收端等待所有下载任务结束后展示；失败附件仍显示占位并可重试。
- 不支持此格式的旧客户端可以显示固定兼容正文。
