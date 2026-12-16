# 特性账本

选型前必查两份清单:**已实现**(防撞车)+ **已拒绝**(防复活)。判死理由不可省——没有理由的拒绝会在下一轮选型被重新翻案。

维护约定:

- 新 feat 合入:把编号+一句话加进「已实现」对应纪元。
- 任何选型被否:当场写进「已拒绝」,附判死理由与证据(CI 实测/数据链路/成本)。
- 因数据源死路而判死的,注明接口与实测数据,防止未来拿同一路线再提。

---

## 一、已实现(撞车黑名单)

教训锚:feat 69 选型 33 个候选连撞 4 个已实现特性;grep 零命中≠未实现,先查本清单再换词根复核。

### 编号纪元 39-61

- 39 曲间过渡 crossfade 三档(关/3s/6s)
- 40 歌单多选模式
- 41 队列移出撤销 snackbar
- 42 跳过歌手屏蔽
~~43 弹幕关键词屏蔽~~ 已随弹幕族整体移除(见拒绝清单)
~~44 弹幕密度~~ 已随弹幕族整体移除(见拒绝清单)
~~45 弹幕字号~~ 已随弹幕族整体移除(见拒绝清单)
~~46 弹幕设置持久化~~ 已随弹幕族整体移除(见拒绝清单)
- 47 歌词分享卡片
~~48 弹幕校时~~ 已随弹幕族整体移除(见拒绝清单);清空队列保留(早期纪元「清除接下来播放」)
- 49 画面比例(fit/fill)
- 50 封面主色渐变
- 51 A-B 段落循环
- 52 清除已播
- 53 进度条缓冲段
- 56 播放诊断(Stats for nerds)
- 57 CC 字幕显示(YTM CC 字幕按钮)
- 58 gapless 迁移阶段1+2(AVQueuePlayer,阶段3 不做见拒绝清单)
- 59 响度均衡 loudnorm
- 60 曲库多选
- 61 批量下载

(54 编号空缺,git log 无对应提交)

### 编号纪元 62-116

- 62 曲库全部随机播放
- 63 队列去重
- ~~64 稍后听 Listen Later~~ 已整体移除(稍后听是视频/追更概念,纯音乐播放器无此需求;模型/枚举/UI/Widget/Siri/深链/烟测窗/钉测全链摘净)
- 65 B站收藏夹导入为歌单
- 66 独立喜欢的歌曲集合页
- 67 本地歌曲别名
- 68 歌单自定义封面
- 69 歌单合并
- 70 歌单置顶
- ~~71 无痕播放~~ 已整体移除(2026-12-15 用户裁定:无痕与本地播放计数/历史记忆语义互斥,纯音乐播放器无此需求;模型 setter/三处 rememberTracks 门控/播放计数守卫/烟测窗/回归快照恢复全链摘净,孤儿 grep=0)
- 72 队列多选批量收藏
- 73 双击封面点赞(音频 like/视频 seek)
- 74 m3u 歌单导出
- 75 m3u 歌单导入
- 76 收藏夹订阅同步
- ~~77 艺人页开始电台~~ 已随电台族砍除(b3d91d5)
- 78 曲库艺人/专辑浏览
- 79 多选加入歌单
- 80 歌单分组
- 81 组内播放
- 82 分组重命名
- 83 分组折叠
- 84 分组自定义排序
- 85 歌单描述
- 86 左半屏亮度滑动
- 87 右半屏音量滑动
- 88 双指缩放画面
~~89 全屏锁定~~ 已整体移除(见拒绝清单)
~~90 弹幕显示区域三档~~ 已随弹幕族整体移除(见拒绝清单)
~~91 画面调节三档滤镜~~ 已整体移除(见拒绝清单)
- 92 全屏滑动进度
- 93 播放控制 Widget(WidgetCommand.parse)
- 94 复制链接+track 深链
~~95 视频画面截图~~ 已整体移除(见拒绝清单)
- 96 队列剩余汇总
- 98 歌单去重
- 99 首页真 feed
- 100 B站 CC/AI 字幕当歌词(app 直连+SESSDATA)
- 101 评论点赞
- 102-112 域前缀纪元,编号未在提交信息出现(见下节)
- 113 快捷指令参数化播放(歌单/固定源 App Intents)
- 115 键盘快捷键(iPad 硬件键盘)
- 116 小组件大尺寸

### 编号纪元 117-169

- 117 iPad 分栏侧栏
- 118 锁屏小组件
- 119 Spotlight 曲库全库索引
- 120 锁屏/灵动岛播控(AudioPlaybackIntent 进程内总线)
- 121 桌面播控 Widget 交互化
- 122 播控/点赞触觉反馈
- 123 iOS 18 控制中心控件
- 124 Siri 语音播控
- 125 剪贴板导入 B站链接
- ~~126 youtubemusic://import 深链导入~~ 已整体移除(唯一消费者是 64 稍后听导入,host 回落未知 host 语义)
- 127 合集详情页批量动作
- 128 Siri 收藏这首歌
- ~~129 Siri 稍后听这首歌~~ 已整体移除(落点随 64 稍后听砍除,语音入口无去处)
- 130 歌单推荐补全(猜你想加入)
- 131 分享面浏览深链(playlist/source 两 host)
- 132 出站深链生成器(AppDeepLink 三 host)
- 133 搜索时长筛选
- 135 音乐区分区榜
- 136 合集存为歌单
- 137 合集分节导航
- 138 UP主合集货架
- 139 热门榜单族(综合热门/入站必刷两块榜已砍 2026-12-15;音乐区 ranking/v2 rid=3 保留)
- ~~140 跳过片头~~ 已整体移除(纯音乐不受 podcast 略听概念影响;政策/store/设置菜单/烟测窗/钉测全链摘净)
- ~~142 跳过片尾~~ 已整体移除(tick 门终曲语义与 140 同批砍除)
- 143 B站话题标签
~~144 弹幕列表面板~~ 已随弹幕族整体移除(见拒绝清单)
- 145 简介时间戳跳转
- 147 语音搜索
- ~~148 精选电台~~ 已随电台族砍除(b3d91d5)
- 149 缓存配额五档
- 150 本地音乐导入
- 151 站外 BV 直达
- 152 b23.tv 短码直达
- 153 Speed dial 快捷瓦片
- 154 下载音质五档
- 155 跳过静音
- 156 搜索最佳匹配置顶卡
- 157 专辑详情页动作对齐
- 158 艺人详情页动作对齐
- 159 合集详情页动作对齐
- 161 打磨批1(repeat-one 手动跳轨解锁+失败面人话+相关推荐重试)
- 162 打磨批2(缓存回执+单曲 next+批量收藏/本地导入回执+云备份失败人话)
- 163 打磨批3(关于页+封面放大 viewer)
- 164 曲库统计页
- 165 队列时长统计
- 166 队列定位跳回
- 167 触感反馈开关
~~168 弹幕发送者屏蔽~~ 已随弹幕族整体移除(见拒绝清单)
~~169 弹幕内容合并~~(30s 窗+xN 徽章)已随弹幕族整体移除(见拒绝清单)
- 170 装机即登录(CI secret 烘焙 SESSDATA/bili_jct,空存储首读播种;smoke/autotest 车道豁免)
- 171 蜂窝独立音质档(音质菜单蜂窝 Section;nil=跟随 Wi-Fi 档;isExpensive 门+data saver 末位定谳;local_cellular_quality_id)
- 177 B站扫码登录(passport QR generate/poll 免签名端点;CoreImage 现渲二维码;confirmed 落 SESSDATA/jct;account 页旗驱动 navigationDestination;badQRResponse/qrCookiesMissing 两 case 归 failureText)
- 178 收进 B站收藏夹(x/v3/fav/resource/deal add=1 写默认收藏夹;rid=aid 走 BiliIDConverter 纯数学;播放页 star chip+队列行菜单项;fire-and-forget 拒单不回退,pushVideoLike 单向同哲学;补片三态 toast 回执——无本地镜像面必须人话回执,已收进/未登录/风控拒绝;autoSmoke/autoTest 豁免真账号写腿,chip 渲染由播放页既有窗自然覆盖)
- 179 收藏亮态回显(LocalBiliFavStore 本地镜像:ok 落地插 bvid,star chip 黄亮+队列菜单「已收进」随态;只镜像本 app 亲手收进的集合——B站无收藏状态读回端点,x/web-interface/archive/has/fav 404 页、has/like 兄弟 -101 实证,故不追踪收藏夹本身)
- 180 锁屏歌词(Lock Screen 卡片显示当前歌词行,Apple Music 式:ContentState.lyricLine 宽容 decodeIfPresent 兼容旧卡;LyricLine.lockScreenText 纯函数——越界/空白行 nil,trim 承重在 CC 字幕裸文本路径,parse 自带 trim;推送节奏=换行才推,传输推(play/pause/seek/切歌)顺带携带;默认开,LocalLockScreenLyricsStore 缺读=on 同 LocalVideoPlaybackStore;关=停推送,下次传输推重写卡片,零 Activity 撤销churn)
- 181 快捷指令查询当前播放(PlaybackInfoIntent 读侧不开前台,Intent ReturnsValue\<String\> 可接后续动作+Siri 念 dialog;LocalNowPlayingInfo 快照由 updateNowPlaying 全事件落盘,900s 陈旧窗严格阈值,只对声称在播降级「可能还在」,暂停态不吃窗;纯函数三支文案+store 往返钉测走隔离 suite,短语并入 MusicShortcuts 单 provider)
- 182 收藏夹订阅后台自动同步(76 送达腿补 BGAppRefresh:FavSyncSchedule 调度门纯函数——stale 按 syncedAt 挑陈账恰 6h 整算陈账 >= 语义,shouldRun 三门开关/非空/陈账非空;App.init 注册赶 finish launching 前,进后台 submitNext 续排,处理器经弱引用驱动 syncFavSubscriptions 只跑陈账 fid 限面;开关 favSyncAutoOn 走 setFavSyncAuto 单路径+设置抽屉行;Info.plist fetch 模式+BGTaskSchedulerPermittedIdentifiers;autoSmoke/autoTest 豁免真网络腿,模拟器 submit 拒绝静默)

- 183 听歌识曲(SHManagedSession 歌曲识别:识曲按钮同列搜索框语音按钮,15s 竞争兜底超时按没听出收口;SongMatchPlan 纯函数住 PlaybackState——searchText nil 收敛可搜判定(空串=可搜,blank 全灭不可搜),verdictText 错误面/没听出双文案全灭没听出;SongRecognizer 包装住 App 侧类型面,SHSession.Result 三 case match/noMatch/error(doc JSON 铁证,noMatch/error 裸 case 不绑关联值),.match(SHMatch)→mediaItems 首条取 title/artist;结果卡可搜=标题艺人+搜索这首歌按钮,不可搜=判词只留关闭;识别与语音搜索互斥,落词走 cleanup 同 147 收口;种子 harnessSongMatch 按钮点消费直落结果卡)
- 184 逐字歌词卡拉OK扫光(沉浸态活动行逐字点亮:KaraokeSweep 纯函数住 Lyrics.swift core 车道——lineEnd 行窗=下一行起点 LRC 语义,尾行/乱序下一行不前进落 +10s 兜底窗,越界归零;highlightedCount 码点前缀插值,端点语义 now 恰等 start 全暗/恰等或越过 end 全亮,零宽窗开局即全亮,空行 0;model liveLyricSeconds 直读 AVPlayer.currentTime() 减 lyricOffset 同 updateLyricIndex 坐标系,NaN 回退 tick 时钟 max(0) 钳;UI 沉浸活动行双层 Text 暗白全行+白亮前缀同字体像素对齐,TimelineView(.animation 0.05s paused:!isPlaying) 逐帧重绘仅活动行,AVPlayer currentTime 非 @Observable 重绘节奏属视图)
- 185 读侧改 B站点赞列表+批量腿补推+文案收藏→点赞(读侧:refreshLikedFromBilibili 直连 x/v2/liked/videos pn/ps 逐页累计——SESSDATA 门(未登录=本地序不动),BiliLiked.Row 双形状解码(bvid 顶层/tuple 嵌套同 flexibleInt 习惯),likedPageDone 早停=空页唯一硬停+缺 count 让位空页规则+到量即停;合并序 LocalLikeStore.merging=远端行权威时间线垫后、本地未推行前置、两侧去重空串丢弃;批量腿:likeQueueBvids 在 plan 后调 pushVideoLikes(plan) 补推本地未推行,分:成功/部分失败/未登录三态回执;文案:批量回执已点赞、队列行菜单点赞/取消点赞、曲库仅点赞——收藏字样归位 65/111/178 收藏夹域,Siri 调用短语"收藏这首歌"是短语面非状态标签不动)
- 186 识曲历史(SongMatchHistoryStore 住 CatalogModels 同 LocalLikeStore 族式:enum static+逐行 JSON blob 存储+宽容逐行解码坏 blob 跳行不炸表+defaults 注入钉测;SongMatchPlan.historyEntry 纯函数住 PlaybackState——可搜=标题艺人快照 verdict 空,不可搜=判词文案进 verdict 标题不落,成功失败都记录;落点=种子腿与真识别腿共用 presentSongMatch 同一记录点,卡片同源;UI=识曲按钮旁时钟图标钮空表淡灰,sheet NavigationStack 包装(裸呈现工具栏死接线),可搜行=标题艺人+搜索钮走 acceptTranscript 主链+时间戳,不可搜行=判词+时间戳,左滑删除 rewrite 整表回写+清空 confirmationDialog,50 条上限 appending 置顶截尾)
- 187 评论区时间戳跳转(BiliVideoDetail.commentSegments 纯函数住 BiliDirect 文件名错位:按行 split omittingEmptySubsequences 复用 descSegments 同一匹配语义 m:ss/h:mm:ss+前置数字/冒链防重+00:00 丢弃,空行零段;UI=CommentsView.messageBody @ViewBuilder 替代裸 Text,逐行 HStack 段渲染,戳段 Button 染青 onSeekStamp?(seconds) 正文段 primary 不变,主楼 .subheadline/回复 .caption 同一函数;sheets 先 dismiss 再回调,评论区收起后才 seek;呈现侧唯一调用点 MusicHomeView presentation case .comments 注入 onSeekStamp→player.seek;种子 smokeSeedComments 行1 带 01:23 行2 纯文本对照,既有评论窗截图自然覆盖零新 probe 零签名风险;钉测 commentSegmentsChecks 多行混排逐行独立/空行零段/空文本空/戳不跨行串扰失配行整行正文)

- 188 凭证过期提醒(BiliCredentialVerdict 纯函数住 CatalogModels:hasCredentials×isLogin 二维判定,凭据缺失压倒一切——过期与未登录在 nav 形状同形(isLogin 均 false),唯一区分信号=本地是否还存 SESSDATA;AccountView 三态接线:ok 照旧/expired=登录已过期横幅+扫码重新登录钮复用 177 isQRLoginPresented 旗/anonymous=原粘贴引导文案不变;hasCredential 在 refresh() 同拍捕获,扫码确认后 onChange 重读自动翻面;钉测 credentialVerdictChecks 四支含双 true/双 false/单侧翻转;零新 smoke probe,112-account 既有窗自然覆盖,CI 烘焙凭据有效照旧渲染、失效则横幅自然现身)
- 189 分享卡保存到相册(SaveToPhotosButton 三张分享卡共用子视图住 ShareCard.swift——歌曲/回顾/歌词卡各在 ShareLink 下补一行;ShareCardSaver 用 PHPhotoLibrary.performChanges 而非 UIImageWriteToSavedPhotosAlbum:后者的失败回调走 delegate 收不到人话错误,performChanges 完成回呼直带错误描述;NSPhotoLibraryAddUsageDescription 仅添加权限 key 进 Info.plist;按钮四态标签 idle/saving/saved/failed 失败可原位重试,保存成功=相册里看得见的物证不弹 toast;零钉测——类型住 App target 不在 core swiftc 清单,且纯 PHPhoto 副作用无 failureText 消费面;零新 smoke probe,分享 sheet 既有窗自然覆盖按钮渲染)
- 190 评论区表情渲染(BiliComment.EmoteSpan+emoteSplit 纯函数住 BiliDirect:一行按含括号 token 再拆,与 187 descSegments 时间戳拆段正交合成——戳段不含方括号/token 不含冒号数字,逐段再拆不重算;未匹配括号块与无闭合尾巴照字面,空文本零段;解码面 reply/main 与 reply/reply 两个 Content 同款改写:content.emote 键即 token 文本,dictionary 级 try? 形状漂移 null/数组/坏条目只弃表情不弃整行,条目 url 可选+空串过滤;BiliComment.emotes 默认 [:] 直构不传零破——烟测种子消息挂 [doge] 真实小黄脸 URL(x/emote/package 实测);UI=messageBody 加 emotes 参,非戳段再进 emoteSplit,token 段 AsyncImage 20pt 内嵌文本行,失败回退 token 字面;钉测 emoteChecks 前中后夹/连续 token 零空段/宽容三形态/楼中楼同构;零新 smoke probe,评论区窗自然覆盖种子行表情渲染)
- 191 评论带图渲染(BiliComment.ImageAttachment struct+fit 纯函数住 BiliDirect:按原始宽高比折算到 maxSide 内展示尺寸,宽高缺失或非正回退正方形——不猜形状;解码面 reply/main 与 reply/reply 两个 Content 同款改写:content.pictures 数组条目 img_src 主键+img_width/img_height 可选,decode 级 try? 形状漂移 null/字符串数组只弃图不弃整行,空 url 条目过滤;BiliComment.pictures 默认 nil 直构不传零破;UI=pictureRow 横排缩略图(AsyncImage scaledToFill+fit 定框,加载中灰底占位),点开 sheet(item:) 黑底大图预览点按关闭,加载失败人话文案;主楼 subheadline 与楼中楼 caption 两调用侧同构;钉测 pictureChecks fit 四形状+缺失/零值回退+解码主形状空过滤+宽容三形态+楼中楼同构;烟种 smoke-rpid-1 挂 320x240 附件(复用 doge 实测 URL),评论区窗自然覆盖缩略行渲染)

- 192 收藏评论(LocalFavoriteCommentStore 住 CatalogModels 同 LocalLikeStore 族式:逐行 JSON blob 存储持久集合+宽容逐行解码坏 blob 跳行不炸表+defaults 注入钉测;FavoriteComment 快照行 rpid/bvid/uname/message/like/action/timeText/avatarURL 七列;model toggleFavoriteComment 快照入 store+镜像 favoriteComments;UI=排序 chip 行书签钮切收藏页签,主楼长按收藏/取消,页签行重构 BiliComment 复用 CommentRow 渲染面,长按取消收藏,回复与时间戳跳转在页签缺省 nil 不可用——收藏行可能来自别的视频;种子 smoke-rpid-* 五行放宽长度限,probe 192-comment-favorite 双拍=主楼收藏→书签 chip→页签呈现收起,settled 断言 favorites 三行;钉测 favoriteCommentStoreChecks 十支含 toggle 往返/重复去重/快照列/弹幕 block store 不串)
- 193 评论举报(CommentReportReason 码表纯数据面住 BiliDirect:8 枚举码 1 垃圾广告 2 人身攻击 3 色情低俗 4 政治敏感 5 暴恐血腥 6 违禁 7 剧透 8 其他,apiValue/label 直排;reportComment 与 likeComment 同 mutations 门禁 SESSDATA+bili_jct csrf,表单 oid=aid&type=1&rpid&platform=web&reason,拒绝不抛错同 BiliLikeOutcome 三态形状,gaia 挑战无 code 落 rejected+stdout 取证;model reportComment 转接三态归一人话文案,fire-and-forget 无本地镜像无回退面;UI=主楼与收藏页签 contextMenu 举报项→confirmDialog presenting 形式挑理由→sheet 级回执行 6 秒自清;钉测 reportReasonChecks 码值逐项+allCases 序即码值升序+label 互异齐全)
- 194 置顶评论(BiliCommentPage.pinned 住 BiliDirect:reply/main cursor 节 top.upper.reply 现行形状+top.upper 直挂 Reply 旧形状两级宽容,漂移 top 缺/null/upper.reply null 只弃置顶不弃整页;mergedComments 纯函数按 rpid 把置顶行从 replies 里摘掉——B 站把置顶行同 rpid 双处放进 replies,不去重会双渲染;UI=listState 头位单独置顶块(pin.fill+「置顶」徽标 caption2 secondary)+Divider,评论体走同一 CommentRow 全继承(时间戳/表情/带图/点赞/回复),contextMenu 收藏+举报照抄列表行;空列表但有置顶时列表面仍在——emptyState 门加 pinnedComment==nil 条件;烟种首行走置顶面=未赞行单列头位带徽标+已赞行留列表,评论区窗自然覆盖,零新 smoke probe;钉测 pinnedCommentChecks 双形状解码+双处去重+漂移三面)
(134 热搜已整体移除→见拒绝清单;146/160 无实现提交,是两轮选型耗尽定谳)
- 195 评论头像直达 UP 主空间页(BiliComment.mid 住 BiliDirect:reply/main 与 reply/reply 两处 Payload.Member 宽容解码走 flexibleUInt64 双形(数字主键+字符串漂移),缺失恒 nil 只丢跳转面不弃整行;UI=CommentRow 头像块(头像+名字+时间整块 Button .plain)点击 onOpenSpace 行上抛,CommentsView navigationDestination(item:) 推 SpaceVideosView(artistName:knownMID:) 直入 member.mid 免 resolve 网络腿同 106 家族,无 mid 评论行头像不可点走原样;烟种两条 mid=3/4 免网络腿;smoke 尾窗 195-comment-space 单拍+settled 两 marker,192 摘 finishSmoke 移交(195 承接 192);钉测 commentSpaceMidChecks 数字/字符串漂移/缺失三面+thread 同契约)
- 196 评论 @提及段直达 UP 主空间页(BiliMention(uname+mid)与 mentionSplit 拆段纯函数住 BiliDirect:@命中段与纯文本段按整词界拆分,名单 uname 精确匹配才成段,Content.members 双处 decodeIfPresent 接线,BiliComment.mentions 成员宽容双形(嵌套/平铺);UI=CommentRow 正文命中段 Button 化 onOpenMention 行上抛,同 195 navigationDestination 推 SpaceVideosView knownMID 直入免 resolve 网络腿,未命中段照字面纯文本;烟种 smoke-rpid-2 带 @SmokeSeeder @不存在的人 双提及mentions 种=一窗双脸证明力;smoke 尾窗 196-comment-mention 单拍,195 摘 finishSmoke 移交(196 承接 195);钉测 mentionChecks hit/unhit/多段/无名单四样板+解码宽容面 emote/mention/picture 三族)
- 197 收藏评论排序(FavoriteCommentSort 纯函数住 CatalogModels LocalFavoriteCommentStore 同族:.collected 保 store 逐行序/.liked 按 like 降序,返回新数组不碰输入;UI=收藏页签排序 chip 组(服务端 chips 换本地重排零网络腿,Capsule 高亮同 orderChips 惯用法),@State favoriteSort 视图本地;烟种 like 12/34 两收藏两序可区分,smoke 尾窗 197-comment-favorite-sort 双拍:collected 序拍1+chip 触发器切 .liked 拍2,视图侧序经触发器闭包写 TestHarness.commentFavoriteSortViewOrder 出站(model 镜像不随本地 @State 翻转不可用),196 摘 finishSmoke 移交(197 承接 196);钉测 favoriteCommentSortChecks collected 逐字/liked 降序/空/单元素/allCases 序/非变异六面;连带 BiliComment+ImageAttachment+BiliMention 三类型 Hashable 合成修 navigationDestination 车道编译潜伏错)
- 198 楼中楼分页加载更多(ThreadPagePlan 纯函数住 CatalogModels:pageCount ceil 折算/nextPage=已消费页数+1(半页 25/40 不卡页码,死防 floor 直除)/hasMore 严格<门语义 loaded==total 收敛;BiliDirect thread(bvid:rpid:pn:) 翻页参数 x/v2/reply/reply ps=20;UI=CommentRow 展开态加载更多药丸(hasMore 门),threadTotal 存服务端 count,loadMoreThread 追加页尾+失败重试统一口 retryThread(首拉失败补页1/加载更多失败补下一页);smoke 尾窗 198-reply-thread-paging 双拍:楼主行插普通列表首位(nestedCount=25 页1=20 药丸在)拍1+replyThreadMoreTrigger 弹注入页2(loaded=25=total 药丸消失)拍2,侧门 TestHarness.replyThreadPageInject[rpid] 按序弹页键缺位=真网络腿,197 摘 finishSmoke 移交链尾(198 承接 197);runner names+免重激活豁免双清单三 marker 挂齐;钉测 threadPagePlanChecks pageCount/nextPage/hasMore 三函数十六面含边界两侧)
- 199 久未听的点赞(ForgottenFavoritesPlan 纯函数住 CatalogModels 同 LocalPlayHistory 镜像同层:likedSet 门(未点赞永不入场)+lastPlayed 存在门(从未播放=还没听过,不是听腻了忘了)+30 天阈值 >= 恰等含端入/差 1 秒不出,输出越久没听越靠前按 value 升序,与输入序无关;lastPlayedTable 镜像住 MusicPlayerModel 跟随 LocalPlayHistory.all() 十处重读点+recordPlay 成功门单点写入;UI=HomeFeedView 久未听 shelf 插在快乐开始与最近播放之间,空集整条隐藏,行卡同最近播放 132pt 族式,点按走 playLibraryTrack 主链,解析经 historyTrack——plan 只放行有播放史的 bvid 故必可解析;钉测 forgottenFavorites 七组单规则独立组:stale 入场/非点赞不入/近期听过不入/无播放史不入/恰 30 天含端/差 1 秒不出/乱序输入 stale-first 排序 stray 行不漏入)
- 200 详情卡 UP 主名直达空间页(详情卡 UP 主名块 Button 化走 openOwnerSpace,已知 d.ownerMid 时 presentedSheet=.spaceVideos(ownerName, ownerMid) mid 直入免 resolve 网络腿同 106/195/196 家族,spaceVideos 自 138 货架面转正式呈现面;smoke 尾窗 200-detail-owner-link 经 TestHarness.detailOwnerTrigger 出站触发器拍转场前后双照,199 摘 finishSmoke 移交(200 承接 199))
- 201 歌单多选「移动到另一歌单」(MoveToPlaylistSheet 住 PlaylistViews 同 MergePlaylistSheet 同构:候选=playlists 排除源歌单自身,performMove=先 addTracksToPlaylist(target) 再 removePlaylistTracks(source, ids:)——add 去重跳过同曲,remove 照常收尾,目标已有同曲仍是移动不复制;工具栏「移动到另一歌单」行+多选批量选中升起 sheet,sheet 内完成移动才 exitSelection(取消保留勾选),源歌单就地消失的行即回执不弹 toast(有本地镜像的写操作两级原则);smoke 尾窗 201-playlist-move 双拍:harnessPlaylistMoveDrill 进多选前 2 行勾选+900ms 后升 sheet(窗1 3s 预算盖 drill),MoveToPlaylistSheet onAppear 读 harnessPlaylistMoveTarget 预选+onChange harnessPlaylistMoveFire 走与移动按钮同一 performMove(消费即复位防跨窗残留);种子 A=[b0,b1,b2] B=[b3],期望移动后 A=1/B=3;200 摘 finishSmoke 移交(201 承接 200))

- 202 歌单多选「添加到另一歌单」(CopyToPlaylistSheet 住 PlaylistViews 与 MoveToPlaylistSheet 同构:候选=playlists 排除源歌单自身,performAdd=addTracksToPlaylist(target, tracks: chosen) 只加不删——同曲去重跳过,目标已有同曲仍是添加不复制;工具栏「添加到另一歌单」行+多选批量选中升起 sheet,与移动行共存于多选工具栏;回执走 appendToast(无本地镜像写操作两级原则,与 move 的状态回执分叉);smoke 尾窗 202-playlist-add 双拍:harnessPlaylistCopyDrill 进多选前 2 行勾选+900ms 后升 sheet,CopyToPlaylistSheet onAppear 读 harnessPlaylistCopyTarget 预选+onChange harnessPlaylistCopyFire 走与添加按钮同一 performAdd;种子 A=[b0,b1,b2] B=[],期望添加后 A=3/B=2(对照 move 终态 A=1/B=3,复制不删源是本次差异判据);201 摘 finishSmoke 移交(202 承接 201))

- 203 历史页多选批量删除(removePlayHistoryBatch([bvids]) 住 MusicPlayerModel:循环 LocalPlayHistory.remove(同步摘 storage/titles/pics/parts 四表行)——纯本地写操作有本地镜像故回执走状态计数不弹 toast(写操作两级原则);HistoryPage 重构为多选模式:列表行点击按 editMode 分流(多选态 toggle 勾选/常态点播该曲),工具栏 editButton 进入/退出+全选,底栏已选 N 计数+删除按钮(与 harness fire 同一 removePlayHistoryBatch,checked.isEmpty 禁用);smoke 尾窗 203-history-batch-delete 双拍:合成键种子 BV1FT30HBatch0/1/2(CI 队列 5 行共用 bvid 派生去重恒 1 行故不走队列派生;bucket 家族同构免挂流),drill 旗经 history onAppear 消费进多选预选最近 2 行,fire 旗 onChange 走与底栏删除同一 removePlayHistoryBatch(3→1 回执,未选行不动);还原净零=双旗清零+titles 表自还(harnessRestore 只盖 storage/pics 两键,110 oldBucket 同款教训;parts 键 private 不可触且本窗种子无 parts 行 remove 对空表无写);202 摘 finishSmoke 移交(203 承接 202))

- 204 队列批量移出撤销(removeQueueIndices(indices: Set<Int>) 住 MusicPlayerModel:剔除保护避开 playing 游标整段移出,给 60/72 批量漏斗接上 41 的 undoable 契约——queueUndoOffer 武装既有撤销 pill 零新增 UI 面,undoQueueChange 整段插回原位;smoke 尾窗 204-queue-batch-undo 双拍:免挂流 harnessSeedIpadPane 种 5 行 playing=0,removeQueueIndices{3,4} 远离游标 5→3 pill 就地武装拍1,ack 后 undoQueueChange 整段插回 count 回 5 游标不动拍2;还原净零走 harnessRestoreQueue(52 契约,不赌 undo 结果);门走 203 restored marker 双门分离(不吃 203 的 ack);203 摘 finishSmoke 移交(204 承接 203))
- 205 历史页多选批量点赞——likeHistoryBvids 住 MusicPlayerModel(only-add 语义:已赞项剔出批量计划,共享尾段 applyBatchLikePlan 抽出给 52 单曲点赞与历史批量同管线);HistoryPage 多选栏点赞钮 + harnessHistoryLikeFire 烟测旗经 onChange 消费同一入口;烟测尾窗 205-history-batch-like 双拍:种 3 行合成历史(预赞 row0),drill+history 两层进多选(history onAppear 消费预选最近 2 行),拍1 多选面自驱 marker,ack 后 fire 走真 likeHistoryBvids 只加 row1(before+1,row2 不沾)拍2 settled;还原净零三表回写+harnessReloadLikes+harnessRestoreHistoryPage;门走 204 restored marker 双门分离(不吃 204 的 ack);204 摘 finishSmoke 移交(205 承接 204))
- 206 队列多选批量播放下一首——queuePlayNextPlan 纯函数(id 归一升序去重+定位 lastPlan==queueIndex 门,插入段 [current+1, current+1+n) 与 63 去重实现同族)+playNextQueueIndices 支持撤销(queueUndo 快照rows/ids/index/shuffledOrder 全量,与 204 移出撤销同管线)+QueueView 批量菜单"下一首播放"项;烟测尾窗 206-queue-play-next 双拍:免挂流种 5 行队列,预选 {3,4} fire 后插 2 行 index=0,undo 还原;门走 205 restored marker 双门分离;205 摘 finishSmoke 移交(206 承接 205)
- 207 曲库多选批量下一首——LibraryView 多选菜单「下一首播放」项复用 appendToQueue(_, next:)(206 同管线,选行插到 playing 行之后,MusicPlayerModel:2870);烟测尾窗 207-library-play-next:harnessSeedQueue 种 5 行免挂流队列(playing=2)+harnessLibrarySelectDrill 侧门直入曲库多选勾前两行(title 序投影),fire 后 count 5→7 index=2,还原摘除 2 行净零;门走 206 restored marker 双门分离(不吃 206 ack);206 摘 finishSmoke 移交(207 承接 206)

- 208 联合投稿贡献者——BiliDirect 解 archive/detail.view 响应 data.staff[](BiliStaffRow:mid/title/label/区别 type 1=UP主 2=剪辑 3=引导),creditsRows 纯函数非 UP 主行折叠「剪辑:名1 名2」;详情卡贡献者 section(UP 主行走既有 openOwnerSpace,非 UP 主行带 mid 走 openOwnerSpace(mid:) 直达空间);烟测尾窗 208-staff-credits:200-detail-owner-link 模板(harnessSetArchiveDetailJSON 注 fixture 双 staff 行+detailOwnerTrigger 同构 staffCreditsTrigger),拍1 卡面行+拍2 fire 推空间 sheet;207 承接 finishSmoke 链尾(208 承接 207)
- 209 CC 字幕多语言选择——BiliDirect 字幕清单解 lan_doc(展示名)+subtitles() 出口双值(cues+lans);pickSubtitleEntry 纯函数 preferredLan 精确命中置顶→兜底第一行→无清单 nil(钉测 subtitlePickChecks 五面);MusicService.loadSubtitles 双值返程,Model 持久偏好 LocalSubtitleLanguageStore(lan/save,与 CC 歌词存储同族)+setSubtitleLanguage 强制重载同一请求链(清时间线+loadState 归 idle 放行重挑),UI=偏好 sheet Picker(行数>1 才露面,lanDoc 展示名回退 lan);烟测尾窗 209-subtitle-lang:免挂流合成单行(bvid=0/cid=0 走 cid 门早退零网络腿)种两行语言菜单双拍(拍1 菜单纯零面 live/stored 空+行数 2,拍2 UI 同款门切换 live=stored=zh-Hans 且 loadState 原样钉早退),还原=行清空+偏好复位+队列快照回写;208 承接 finishSmoke 链尾(209 承接 208)
- 210 CC 字幕双语对照——BiliDirect.subtitles() 三值出口补 translationURL(CC 清单 companion 翻译轨),MusicService.loadSubtitles 透传;LyricLine.alignTranslationLines 纯函数把翻译行绑到 |delta|<0.5 严格窗内最近主轨行并重写 time 使秒键直查命中(恰等值与未匹配行丢弃,钉测走同条目);Model subtitleDualAvailable 门(主轨行就绪+翻译轨非空)+subtitleTranslationBySeconds 查表+填表走 alignTranslationLines,状态切换清时间线;LyricsView 行内双语渲染+translationToggle;烟测尾窗 210-subtitle-dual 承接 209 finishSmoke 移交,免挂流合成种子双拍(拍1 净零基线 dual=true+查表 note,拍2 关闭还原 dual=false),三 marker 进 runner 白名单(209 承接 208)
- 211 曲库字母索引条——PlaybackState 三纯函数:libraryIndexLetters(首现去重按行序,非 A-Z 字符归 # 桶)、libraryIndexAnchor(字母首行锚)、libraryIndexLetter(atY:height:)(分段命中+上下钳制+零高度/空表 nil,钉测 libraryIndexChecks 三函数 13 面);LibraryView 右缘竖排索引条(ScrollViewReader 滚动跳锚+拖拽映射 hit),Model harnessLibraryIndex 三键(lettersOut/fire/jumpedTo)视图回写;烟测尾窗 211-library-index:210 restored marker 承接,isLibraryPresented 挂面板(harnessSeedLibraryLetters 种 A-H 净零免挂流),拍1 fire "D" 证 jump+fireCleared,拍2 fire "H" 证尾锚,还原三键清零+面板归位;210 承接 finishSmoke 链尾(211 承接 210)
- 212 选夹收进——BiliDirect.favVideo 增显式 folderFid 过桥（选夹行 fid 逐字过桥，缺省仍走默认夹解析）； favToBilibili(bvid:folderID:folderTitle:) 新重载，pushVideoFav 消费 toast（SongMatchPlan.favFolderToast 纯函数六面：成功带夹名/默认面/空白 trim 归默认/未登录/拒单/ok 优先，钉测 favFolderToastChecks）； LibraryCollections BiliFavTargetSheet 选夹列表 sheet（取消+fire onChange 走真回调报「fid|title|bvid」）， Model pendingFavTargetBvid 呈现前钉 bvid+isFavTargetPickerPresented+harnessFavTarget 三键（Out/Fire/Fired）+harnessSeedFavTargetFolders/harnessClearFavTarget； 烟测尾窗 212-fav-target 承接 211 restored marker：拍1 种两夹（ASCII 名）证 Out 回显+pending 在位， 拍2 fire "1" 证真回调回执+Fire/pending 清零， 还原关 sheet+三键清零； 三 marker 进 runner 白名单； 211 从 finishSmoke 链尾移交 212
- 213 播放速度——PlaybackSpeedPlan 纯函数(tiers 0.5/1/1.5/2 清单+sanitizeTier 严格档位清单脏值一律回 1.0 不就近钳制+effectiveRate hold 压倒 2x+tierLabel 整档 Int/半档小数,钉测 playbackSpeedChecks);Model userSpeedTier 跨启动持久(启动 sanitize 回 1.0)+setUserSpeedTier 持久化腿+activePlaybackRate 折算与 hold 通道合一(菜单是持久档唯一写入者,hold 只压倒不改变),播放页 ⋯ 菜单 YTM 四档 Menu;烟测尾窗 213-speed-menu 免挂流:fire didSet 消费走 setUserSpeedTier 真路径(菜单本体探测摸不到,211 同门),拍1 合法 1.5 落地 Out tier/rate 回显,拍2 脏值 1.3 打回 1.0,还原持久档归 1.0+三键清零;212 从 finishSmoke 链尾移交 213

- 214 我的关注列表页——PlaybackState.followedArtistRows 纯函数(followed 码点序 × libraryArtists 聚合曲数,关注但无曲照列 count 0)+followedArtistsTitle 计数徽章标题(0 藏徽章),钉测 followedArtistsChecks 五面(空集/无曲 0/重复行聚合/拉丁-CJK 混排/徽章);PlayerSheet .followings + LibraryView 菜单入口 Label(person.badge.checkmark)+FollowedArtistsPage 列表页(行=关注名+曲数,swipe 取消关注走 toggleFollowedArtist 真路径=艺人页 chip 同门,行点击进 ArtistDetailView,空态 ContentUnavailableView,标题走 followedArtistsTitle);烟测尾窗 214-followings 免挂流:种 A-C 加超集行,拍1 Out 码点序回显+fire "B" 取消关注走真回调(关注集合与 Out 同步缩),拍2 restore 走 LocalFollowedArtistStore.toggle 真路径(非 UserDefaults 裸写),还原三键清零+关注集合清空;213 从 finishSmoke 链尾移交 214

- 215 屏蔽歌手管理页——PlaybackState.blockedArtistRows 复用 FollowedArtistRow 形状(屏蔽集为真源×libraryArtists 计数聚合,码点序,未缓存 count 0)+blockedArtistsTitle 空集藏徽章,钉测 blockedArtistChecks 四面;PlayerSheet .blockedArtists+LibraryView 菜单入口 Label(person.badge.minus)+BlockedArtistsPage(行=艺人名+曲数,swipe 取消屏蔽走 toggleBlockedArtist 真路径=队列行菜单屏蔽同门,空态 ContentUnavailableView);烟测尾窗 215-blocked 承接 214 restored marker:种 Aster/Bravo 拍1 Out 码点序回显,拍2 fire "Bravo" 真路径 Fired 回显+Out 收缩,还原三键清零+store 清空;214 从 finishSmoke 链尾移交 215

- 216 单曲别名管理页——PlaybackState.AliasRow(bvid+alias+originalTitle)+aliasRows(别名 store 为真源×曲库标题补原名列,码点序,别名行无曲库条目照列 originalTitle 空)+aliasesTitle 空集藏徽章,钉测 aliasRowChecks 五面(空 store 零行/无曲库条目原名列空/混合键码点序 Aster|Bravo|晴天/同名并列按 bvid 决序/标题双态);PlayerSheet .aliases+LibraryView 菜单入口 Label(character.textbox)+AliasesPage(行点击改名 alert 走 setTrackAlias 真路径=队列行菜单改名 prompt 同门,trim 空或等于原名净零移除,swipe 恢复原名走 removeTrackAlias,空态 ContentUnavailableView);烟测尾窗 216-aliases 承接 215 restored marker:store 先清再种 "b1=Aster,b2=Bravo" 拍1 Out 码点序回显,拍2 fire "b2|Sunny" 真路径改名 Fired 回显+Out 收缩,还原三键清零+store 清空;215 从 finishSmoke 链尾移交 216

- 219 歌单页网格视图切换——PlaybackState.playlistGridColumns(width:) 纯函数(nil/NaN/≤0→2 列保底,≥600→3,180/420/599→2)+MusicPlayerModel playlistViewModeIsGrid UserDefaults 持久+togglePlaylistViewMode(note+Out 重写)+harnessGrid 三键(harnessGridFire 火种消费走 togglePlaylistViewMode 真路径/harnessGridOut/harnessGridFired)+harnessClearGrid(强制回 list 落盘+三键清零);PlaylistViews 工具栏切换钮(系统 grid/list 图标)+isGrid 分支:网格走 PlaylistGridTiles(置顶区与普通区各自 LazyVGrid,列数由纯函数按 GeometryReader 宽度门控)+PlaylistGridTile(PlaylistCover stretch 模式同宽自适应=复用 68 封面渲染器,名+「N 首」,置顶 📌,本地封面缺位用曲库前 4 张 artworkURL 兜底),点击 PlaylistDetailView 与列表行同真路径;列表分支原样保留(editMode+onMove 拖动重排只属于列表形态,网格天然不可拖);烟测尾窗 219-grid 承接 218 restored marker(双门分离铁律不吃前一窗 ack):呈现态归零+harnessClearGrid 防跨 launch 网格残留,拍1 开歌单页证 onAppear 首写 Out=list,拍2 fire「toggle」证真路径翻转 Out=grid+Fired 回显+fireCleared,还原关 sheet+harnessClearGrid+三键清零 allCleared(本窗免挂流纯呈现态);grid marker 进 runner 白名单两处(names= 与 !=);218 链尾 finishSmoke 移交 219(摘调用不是写注释,grep 全仓唯一真路径持有者=219 尾窗);账本补 219 新条目
- 220 相似歌手 shelf——PlaybackState.similarArtistRows(seed:playlists:dayArtistSets:blocked:limit:) 纯函数:零网络从本机数据折共现榜——歌单共现每位歌手+2(同歌单重复行一票,取先遇到的歌单名作证据文案)+同日共听每位歌手+1(无歌单证据文案「同日收听」),去重键与曲库 artistIndices 同门大小写折叠,seed 自己/屏蔽歌手/空名一律不入榜,排序分数降序再名字码点升序,limit 非正防御空,SimilarArtistRow.viaIsPlaylist 哨兵防歌单名撞「同日收听」歧义;钉测 similarArtistChecks 七面(playlistOnly/dayOnly/stacked 叠源/caseless/seedSelf/ordered/truncated);MusicPlayerModel 艺人页 onAppear 无条件写 harnessSimilarOut 基线+相似行点击真路径(view 本地旗 isSimilarArtistPresented sheet-over-sheet)深页 onAppear 同一真源换页重算+harnessSimilarFire 火种 onChange 消费+harnessSeedSimilarArtists/harnessRestoreSimilarArtists 种清;LibraryView 艺人页相似歌手区;烟测尾窗 220-similar 承接 219-grid-restored marker(双门分离铁律不吃前一窗 ack):种三歌手 Aster/Bravo/Charlie(Bravo 同歌单双行 dedupe 面)+RzSimilar 探针歌单,拍1 开 Aster 页证 Out=Bravo|RzSimilar|2,拍2 fire「Bravo」证深页 Out=Aster|RzSimilar|2+Fired 回显,还原排空呈现栈+restore 库快照+删探针歌单+三键清零 allCleared;similar marker 进 runner 白名单两处(names= 与 !=);219 链尾 finishSmoke 移交 220(摘调用不是写注释,grep 全仓 14 处=13 错误分支兜底+220 尾窗唯一真路径);账本补 220 新条目
- 221 智能下载(点赞自动预热离线)——StreamCache.smartDownloadPlan(liked:cached:local:enabled:limit:) 纯函数(开关总门+已在设备 cached/local 行剔除+重复保首现+limit 非正防御空/截断按序,只点名不点火——热身仍是 182 kickPrecache 引擎,资格 guard 防双跑);LocalSmartDownloadsStore(UserDefaults 持久,absent-key-reads-on 向后兼容 182 默认开);MusicPlayerModel isSmartDownloadsOn 开关绑定(didSet 持久化+harnessSmartOut 回写 on/off)+smartDownloadLiked(toggleLike 内部点亮:resolvable=libraryTrack 过滤 isLocal,cached 用 isAudioCached,plan 非空才 kickPrecache,单行报题/多行报计数 toast+note+harnessSmartOut=plan.count,空计划静默=点赞本就有自己的反馈面);设置页 Toggle「智能下载点赞歌曲」;根层 onChange 消费 harnessSmartFire:「like:bvid」走 toggleLike 真路径(曲库行点赞同门)、「toggle」走开关绑定同门,Fired 回显同刻清空;harnessSeedSmartDownloads/harnessRestoreSmartDownloads(库快照还原+摘赞+开关回开+三键清零);core 钉测 smartDownloadPlanChecks 八面(开关总门/新鲜行/已缓存剔除/本地导入剔除/重复保首/limit 截断按序/零 limit 惰性/全在设备空计划)+Store absent-key-reads-on 往返三钉;烟测尾窗 221-smart 承接 220-similar-restored marker(双门分离铁律不吃前一窗 ack):残留防御呈现态归零+restore,拍1 fire「like:BV1FT30SmD0」证 Out=1(探针行唯一入计划)+Fired+fireCleared,拍2 fire「toggle」证 Out=off 真路径翻转+Fired 回显,还原 restore+三键清零+开关回开+摘赞断言 allCleared→restored marker;链尾 finishSmoke 由 220 移交 221(摘调用不是写注释,唯一真路径持有者=221 尾窗);smart marker 进 runner 白名单两处(names= 与 !=);cid=0 种子行走下载漏斗惰性 false 零网络(73 行先例),本窗免挂流;账本补 221 新条目
- 222 下载完成本地通知——StreamCache.downloadNotifyBody(finished:total:title:) 纯函数三分支(零/负 finished 与零 total 防御 nil=真路径不发通知;全成单首带题名「已下载「T」」、无题名计数「已下载 1 首」;全成多首「已下载 N 首」只报数不报题;部分完成「M 首已下载，K 首失败」忽略题名);core 钉测 downloadNotifyBodyChecks 八面(零 finished 失败面不通知/空批不通知/负数惰性/单首带题/单首无题计数/多首计数/部分拆分/部分忽略题名),注册 CorePlaybackTests 调度;AudioCache DownloadNotifier(UserNotifications 授权请求+post(body:),失败静默=通知是增益面不阻塞下载);MusicPlayerModel downloadTracks 尾部接线——汇总 toast 文案走 downloadNotifyBody ?? 兜底「下载时出现问题，请稍后重试」,finished>0 才 notifyDownload(body:)(全失败批次=只 toast 不通知),notifyDownload 写 harnessNotifyOut="posted:"+body 再投通知;MusicHomeView 根层 onChange 消费 harnessNotifyFire(「finished:total[:title]」→consumeHarnessNotifyFire 真路径与 downloadTracks 汇总同门)+harnessNotifyFired 回显同刻清空+harnessClearNotify;烟测尾窗 222-notify 承接 221-smart-restored marker(双门分离铁律不吃前一窗 ack):残留防御呈现态归零+clear,拍1 fire「2:3」证 Out=posted:2 首已下载，1 首失败,拍2 fire「1:1:smooth」证 Out=posted:已下载「smooth」+Fired 回显+fireCleared,还原 presentedSheet 归零+clear+三键清零 allCleared→restored marker(本窗免挂流纯通知函数面,3s cadence 调度同前窗);notify marker 进 runner 白名单两处(names= 与 !=);221 链尾 finishSmoke 移交 222(摘调用不是写注释,grep 唯一真路径持有者=222 尾窗);账本补 222 新条目
- 223 曲库「已下载」筛选——libraryRows 增 downloadedBvids 可选集参数(单遍过滤 nil=全量直通,flag 关不进多集合分支)+visibleLibraryIndices 增 downloadedOnly/downloadedBvids 形参(默认值向后兼容,现有调用零改动);真源集合在 MusicPlayerModel.visibleLibraryIndices wrapper 现算=本地导入 isLocal ∪ 音频缓存 audioCache.contains(与 221 智能下载 on-device 判定同门;只在开关打开时读缓存面——曲库列表每帧重建,关着不碰 audioCache);LibraryView 加 @State downloadedOnly+Toggle「已下载」入筛选区+行数联动;core 钉测 libraryDownloadedChecks 七面(flag off 忽略集合/成员存活/双成员保序/空集清空/liked∩downloaded 交集/plays 排序保持/recent 排序保持);烟测尾窗 223-libdl 承接 222-restored marker(双门分离铁律不吃前一窗 ack):残留防御呈现态归零+三键清零,种 libdl0/libdl1 两行(libdl0 写 1 字节缓存文件 BV1FT30LbD0-0.audio——0 字节过不了 directoryEntries size 门,空文件永进不了 audioCids;libdl1 裸行)+audioCache.refresh 重建,fire 消费门挂 LibraryView onChange(211 同门:探针先 isLibraryPresented 再 fire),拍1 fire「off」证基线全量 T>0,拍2 fire「on」证 Out=T-1 恰 libdl1 被筛出(等价 libdl0 命中缓存——D1 无文件不可能命中,恰一行出列排除双留/双出/反向三态,差分对网络窗遗留缓存污染行免疫)+Fired 回显,还原收曲库页+快照回写+摘缓存文件+refresh+三键清零 allCleared→restored marker(本窗免挂流纯种子态,3s cadence 调度同前窗);libdl marker 进 runner 白名单两处(names= 与 !=);222 链尾 finishSmoke 移交 223(摘调用不是写注释);账本补 223 新条目
- 224 缓存孤儿清理——StreamCache.orphanCacheBvids 纯函数(cached 保序遍历+seen 去重保首现,kept 集不含即孤儿,按 bvid 判不按 cid——一个 bvid 的所有缓存组同判,清理侧按组逐删;空保留集合把全部缓存判孤儿,调用侧总传真实 keep 集,空集面交钉测)+MusicPlayerModel.cacheKeepBvids(五播放面真实持有 bvid 的并:曲库∪点赞∪历史∪歌单∪队列)+cacheOrphanBvids 计算属性+cleanOrphanCache(先快照孤儿 bvid 列表再逐组删——remove() 内部 refresh 会让列表在遍历中缩水,快照后删防跳行)+note;core 钉测 orphanCacheBvidsChecks 六面(空缓存惰性零孤儿/非空保留救不了空缓存/空 kept 全出/保序_cached 首现序幸存者抽取/重复 bvid 保首现只点名一次/保留超集出空),注册 CorePlaybackTests 调度;CacheView 管理页 body 顶一次性算孤儿集(菜单计数与行标记同一真源,行级只查集不逐行重算 keep 并)+行级橙色「孤儿」徽标+Menu 顶部 destructive「清理孤儿缓存」项(sparkles;行消失即状态回执,toast 补计数——已清理 N 首孤儿缓存/没有可清理的孤儿缓存,零孤儿也回话防按下零反馈);harness 三键 harnessOrphanFire/Out/Fired(根层 onChange 消费——清理面无页可开,探针不开页也命中:「orphans」refresh 后按 cacheOrphanBvids 计数写 Out=orphans:N(检测真源),「clean」走 cleanOrphanCache 真路径写 Out=cleaned:N,Fired 回显同刻清空防重复,211 火种同门)+harnessSeedOrphan/harnessRestoreOrphan(种子 BV1FT30Orph0-0.audio 1 字节非空——directoryEntries 滤 0 字节空文件,合成 BV 不在任何播放面 → keep 集必不含,是全缓存唯一孤儿,网络窗污染行全在 keep 集;restore 摘文件+refresh+三键清零);烟测尾窗 224-orphan 承接 223-libdl-restored marker(双门分离铁律不吃前一窗 ack,retries 3840 深锚):残留防御呈现态归零+三键清零+摘残留种子文件,拍1 fire「orphans」证 Out=orphans:1(恰一枚差分排除双留/多出,对污染行免疫),拍2 fire「clean」证 Out=cleaned:1 且种子文件被摘(恰好一枚删净同时排除双删/零删两态),还原摘文件+refresh+三键清零 allCleared 断言→restored marker(本窗免挂流纯文件种子态,3s cadence 调度同前窗);orphan marker 进 runner 白名单两处(names= 与 !=);链尾 finishSmoke 由 223 移交 224(摘调用不是写注释);账本补 224 新条目
- 225 库内歌词全文搜索——LyricsSearch 纯函数族(matches(query:entries:limit:) 空白查询零命中,isHit 大小写折叠逐行匹配,命中行按 bvid 排序与 entries 顺序无关,limit 有序截断/超命中数不变;snippet(line:query:max:) 无命中行头部截断回退,命中行三向省略——头部命中只带尾省略/尾部命中只带头省略/中部命中双省略,max≤行长直返)+LocalLyricsStore UserDefaults 歌词侧车(键形状 bvid-cid,save 空行丢弃+幂等覆盖+多行 \n 拼接,text 查读,entries() 全库快照,remove/removeAll);写入侧=挂载腿歌词落盘(MusicPlayerModel 流加载处 effectiveLyrics 逐行存——有词才入库);删链=AudioCache.removeFile 同步 LocalLyricsStore.remove+clear removeAll(歌词生命周期与缓存文件同生共死,搜索库不挂尸);UI=MusicSearchView lyricSearchMatches(查询真源 LocalLyricsStore.entries() 已加载歌词,UP 主子面挂歌词命中语义不通)+命中行 lyricMatchRow(snippet 展示),core 钉测 lyricsSearchChecks(store 面: 键形状/查空/空行丢弃/幂等覆盖/多键共存/单删/全清;纯函数面: 空白零命中/CJK 精确命中/latin 折叠双条目/命中按 bvid 排序与输入序无关/limit 有序截断/limit 超命中数不变/isHit 空白拒+折叠对/snippet 短行直返/max 恰等/snippet 长行三向省略/无命中头部截断),注册 CorePlaybackTests 调度;harness 种还双键 harnessSeedLyrics/harnessRestoreLyrics(种子 BV1FT30Ly2250 cid 7 两行 ASCII 合成词族「Quartz Moonlight Over The Harbor」/「Evening Tide Collides Gently」,只写 UserDefaults 不碰 audioCache——歌词纯文本侧车无 refresh)+双键 harnessLyricsQuery/harnessLyricsOut(MusicSearchView onAppear 消费火种查询后回写 hits:N,消费门先 isSearchPresented 再 fire 211 同门);烟测尾窗 225-lyrics 承接 224-orphan-restored marker(双门分离铁律不吃前一窗 ack,retries 3840 深锚):残留防御呈现态归零,拍1 fire「quartz」小写证 Out=hits:1(大小写折叠命中 Quartz 行,恰一行差分排除双留/双出/反向三态),拍2 关后重开 sheet fire「COLLIDES」全大写证 Out=hits:1(命中第二行 Tide 行——反证大小写不敏感,换词跟随非粘连),还原关 sheet+摘种子+Query/Out 双键清零 allCleared 断言→restored marker(本窗免挂流纯种子态,3s cadence 调度同前窗);lyrics marker 进 runner 白名单两处(names= 与 !=);链尾 finishSmoke 由 224 移交 225(摘调用不是写注释);账本补 225 新条目
- 227 收听时段热力图——ListenStats.hourHistogram(history:calendar:) 24 格直方图(每格数一条 history 条目落进哪个本地小时,history 与 activeDays 同源同契约 bvid→最近播放戳,calendar 注入钉死小时边界)+peakHour(_:) 峰值格(空集 nil/并列取最小格),core 钉测 hourHistogramChecks 注册 CorePlaybackTests 调度 157 行;模型面 listenStatsHourBins/listenStatsPeakHour 统计页同真源,harness 七键 Fire/Out/Fired+Seed/SeedOne/Restore+Outcome 形状判定——Out 判值走「非零格数:总计数」形状而非具体小时(跨小时边界免疫),种子把 LocalPlayHistory 整库换成同小时格合成两枚(真历史快照进 capture 键 restore 原样写回保证 histogram 全库纯净不掺真历史行,直写 storageKey 绕 record 的 isPaused 门零旗子副作用,170 烘焙凭据安全门同因——探针变真账号写操作的持久层一概不走);UI=LibraryStatsPage StatsHourHeatCard 24 根竖条热力图(峰值格高亮,barHeight 计数线性缩放);烟测尾窗 227-heatmap 承接 226-csv-restored marker(双门分离铁律不吃前一窗 ack,retries 3840 深锚):呈现态归零+Restore 幂等前置(上次窗崩在 restore 前残留的合成库也被清回),拍1 fire「heathot」证 Out=hh:1:2(恰一格计数 2——零命 hh:0:0/单枚 hh:1:1/双格扩散三态全排除),拍2 摘 b2 重种单枚 fire「heatone」证 Out=hh:1:1(计数跟随非粘连),还原 capture 写回+三键清零 allCleared 断言→restored marker(免挂流纯种子态零网络腿);heatmap marker 进 runner 白名单两处(names= 与 !=);链尾 finishSmoke 由 226 移交 227(摘调用不是写注释);账本补 227 新条目
- 228 收听趋势+连听——ListenStats.dayTrend(history:today:days:calendar:) N 天逐日计数趋势数组(每格数当天落格的 history 条目数,空集全零填充,today 锚定最右格,calendar 注入钉死日界)+streakDays(history:today:calendar:) 从今天往回连续有播放天数(今天无播不向前追溯,逐日 startOfDay 比对),core 钉测 dayTrendChecks(空集全零/单枚落当日/昨日落第二格/两枚聚合/14 天窗口截断/连听逐日/断档归零/今天无播 streak 不追溯)注册 CorePlaybackTests 调度 158 行;模型面 listenStatsDayTrend(days:14)/listenStatsStreakDays 统计页同真源;UI=LibraryStatsPage StatsTrendCard 14 天迷你趋势条+连听天数徽章;烟测尾窗 228-trend 承接 227-heatmap-restored marker(双门分离铁律不吃前一窗 ack,retries 3840 深锚):种子 harnessSeedTrend 把 LocalPlayHistory 整库换成今昨两日各一枚合成条目(真历史快照进 harness_trend_capture 键 restore 原样写回,直写 storageKey 绕 record 的 isPaused 门零旗子副作用,170 烘焙凭据安全门同因),Outcome 形状判定「非零日数:总计数:连听」不判具体日期(跨日界免疫),拍1 fire「trendhot」证 Out=dd:2:2:2(两日各一枚——零命 dd:1:1:1/单日聚合 dd:1:2:1/双格扩散计数>2 三态全排除),拍2 harnessSeedTrendOne 摘昨日重种单枚 fire「trendone」证 Out=dd:1:1:1(计数与连听同步收缩,fire 消费同门 Fired 回显后同刻清空),还原 capture 写回+三键清零 allCleared 断言→228-trend-restored marker(本窗免挂流纯种子态零网络腿);trend marker 进 runner 白名单两处(names= 与 !=);链尾 finishSmoke 由 227 移交 228(摘调用不是写注释);账本补 228 新条目
- 229 收听星期分布——ListenStats.weekdayHistogram(history:calendar:) 7 格星期直方图(格 0=周日…6=周六,每格数一条 history 条目落进哪个本地星期,history 与 hourHistogram/dayTrend 同源同契约 bvid→最近播放戳,calendar 注入钉死星期边界不漂移)+peakWeekday(_:) 峰值格(空集 nil/并列取最小格)落 CatalogModels.swift ListenStats;模型面 MusicPlayerModel.listenStatsWeekdayBins/listenStatsPeakWeekday 与统计页同真源;UI=LibraryStatsPage StatsWeekdayCard 7 根竖条热力图(峰值格高亮,barHeight 计数线性缩放);core 钉测 weekdayHistogramChecks(注册 CorePlaybackTests 调度 159 行)多面:空集全零/单条目落格/多条目同格聚合/跨格分布/周日周六两端/calendar 固定时区钉星期边界/peakWeekday 空集 nil/单峰/并列取最小格;烟测尾窗 229-weekday 承接 228-trend-restored marker(双门分离铁律不吃前一窗 ack,retries 3840 深锚):harness 七键 Fire/Out/Fired+Seed/SeedOne/Restore+Outcome——种子把 LocalPlayHistory 整库换成两个不同星期格各一枚合成条目(真历史快照进 capture 键 restore 原样写回,直写 storageKey 绕 record 的 isPaused 门零旗子副作用,170 烘焙凭据安全门同因),Outcome 形状判定「非零日数:总计数」不判具体星期几(跨星期边界免疫);呈现态归零+Restore 幂等前置,拍1 fire「weekhot」证 Out=ww:2:2(恰两格各计数 1——零命 ww:0:0/单格聚合 ww:1:2/双格扩散计数>1 三态全排除),拍2 SeedOne 摘一格重种单枚 fire「weekone」证 Out=ww:1:1(计数跟随非粘连;fire 消费同门 Fired 回显后同刻清空),还原 capture 写回真历史+三键清零 allCleared 断言→229-weekday-restored marker(本窗免挂流纯种子态零网络腿);weekday 三 marker 进 runner 白名单两处(names= 与 !=);TestHarness runSmokeChain 尾部 weekdayProbe 3s cadence 并列挂接;链尾 finishSmoke 由 228 移交 229(摘调用不是写注释);顺带修 228 StatsTrendCard.dayLabels Int 直插丢 String() 编译错;账本补 229 新条目
- 230 收听月度趋势——ListenStats.monthTrend(history:today:months:calendar:) 12 月逐月计数趋势数组(每格数该自然月落格的 history 条目数,空集全零填充,today 锚定最右格,months 非正数窗口返回空,calendar 注入钉死月界与 hourHistogram/dayTrend/weekdayHistogram 同源同契约 bvid→最近播放戳)+peakMonth(_:) 峰值格(空集 nil/并列取最小格)落 CatalogModels.swift ListenStats;模型面 MusicPlayerModel.listenStatsMonthBins/listenStatsPeakMonth 与统计页同真源;UI=LibraryStatsPage StatsMonthTrendCard 12 根竖条趋势图(月份标签「N月」由 Calendar 反推,峰值格黄色高亮,barHeight 计数线性缩放,标题「最常听月份N月」);core 钉测 monthTrendChecks(注册 CorePlaybackTests 调度 160 行)多面:空集全零 12 格/两枚 12 月聚合落尾格/11 月落格 10/2026-01 锚首格/2025-12 窗口前截断全零/11-30 23 时与 12-01 0 时各归各月/月数 0 空窗/peakMonth 全零 nil/7 月胜 12 月单峰/并列取最早格;烟测尾窗 230-month 承接 229-weekday-restored marker(双门分离铁律不吃前一窗 ack,retries 3840 深锚):种子复用 228 的 harnessSeedTrend(今昨两日各一枚合成条目——同自然月两枚同格,真历史快照 harness_trend_capture 键 restore 原样写回,免挂流纯种子态零网络腿),呈现态归零+Restore 幂等前置,harnessMonthOutcome 形状判定「非零月数:总计数」不判具体月份(跨月界免疫),拍1 fire「monthhot」证 Out=mm:1:2(恰一月计数 2——零命 mm:0:0/双月扩散 mm:2:* 三态全排除),拍2 harnessSeedTrendOne 摘昨日重种单枚 fire「monthone」证 Out=mm:1:1(计数跟随非粘连;fire 消费同门 Fired 回显后同刻清空),还原 harnessRestoreTrend 写回真历史+三键清零 allCleared 断言→230-month-restored marker;month 三 marker 进 runner 白名单两处(names= 与 !=);TestHarness runSmokeChain 尾部 monthProbe 3s cadence 并列挂接;链尾 finishSmoke 由 229 移交 230(摘调用不是写注释);账本补 230 新条目
- 231 收听纪录——ListenStats.busiestDay(history:calendar:) 全史最高单日(逐条 history 条目按 startOfDay 落格计数,并列取最早日,空集 nil;与 228 dayTrend 的 14 天窗口截断相对——本函数无窗口不截断,吃全史)+busiestMonth(history:calendar:) 全史最高单月(按月落格计数,并列取最早月,空集 nil;与 230 monthTrend 的 months 窗口相对——全史不截断)落 CatalogModels.swift ListenStats;模型面 MusicPlayerModel.listenStatsBusiestDay/listenStatsBusiestMonth 与统计页同真源;UI=LibraryStatsPage StatsRecordCard 双行纪录卡(单日「M月d日 · N次」与单月「N年M月 · N次」由 Calendar 反推文案,recordText(_:unit:) 统一格式化,空集显示「暂无纪录」);core 钉测 recordsChecks(注册 CorePlaybackTests 调度 161 行)多面:空集 nil/单枚落今日/同日聚合计数/多日并列取最早/跨月聚合/跨年窗口历史同月并列取最早月/日与月互不粘连(最高日与最高月独立求解)/calendar 固定时区钉日界月界;烟测尾窗 231-records 承接 230-month-restored marker(双门分离铁律不吃前一窗 ack,retries 3840 深锚):种子复用 228 的 harnessSeedTrend(今昨两日各一枚合成条目,同自然月两枚同格,真历史快照 harness_trend_capture 键 restore 原样写回,免挂流纯种子态零网络腿),呈现态归零+Restore 幂等前置,harnessRecordsOutcome 双真源形状判定「非零日数:总计数」日面+「非零月数:总计数」月面合写 Out=rr:d1m2(恰一最高日两枚同月聚同格——零命 rr:d0m0/双日扩散 rr:d2*/单月空 rr:*m0 三态全排除;判值不判具体日月,对今天几号几月全免疫),拍1 fire「recordshot」证 Out=rr:d1m2,拍2 harnessSeedTrendOne 摘昨日重种单枚 fire「recordone」证 Out=rr:d1m1(计数跟随非粘连;fire 消费同门 Fired 回显后同刻清空),还原 harnessRestoreTrend 写回真历史+三键清零 allCleared 断言→231-records-restored marker;records 三 marker 进 runner 白名单两处(names= 与 !=);TestHarness runSmokeChain 尾部 recordsProbe 3s cadence 并列挂接(startIfRequested/runSmokeChain 双签名同扩 recordsProbe 参数);链尾 finishSmoke 由 230 移交 231(摘调用不是写注释,grep 14 处=1 链尾+13 parking 兜底);账本补 231 新条目
- 232 收听概览——ListenStats.uniqueTracks(playCounts:) 不同曲种计数(键数去重,空集 0,0 计数键不算种)+listeningDays(history:today:calendar:) 收听跨度天数(history 与 hourHistogram 同源同契约 bvid→最近播放戳,逐键 startOfDay 去重计覆盖天数,首末两端含,空集 nil;与 228 streakDays 的「连续天数断档即止」相对——本函数数首末覆盖跨度,中间断档不截断)+dailyAverage(total:days:) 日均次数(floor(total÷days),days<=0 回 0)落 CatalogModels.swift ListenStats;模型面 MusicPlayerModel.listenStatsUniqueTracks/listenStatsListeningDays/listenStatsDailyAverage 与统计页同真源(总次数走既有 listenStatsTotal=totalPlays(playCounts),三面两真源拼一面);UI=LibraryStatsPage StatsOverviewCard 三列概览卡(收听跨度「N 天」spanDays 空集「暂无」/听过曲种「N 种」/日均播放「N 次」);core 钉测 overviewChecks(注册 CorePlaybackTests 调度 162 行)多面:uniqueTracks 空集 0/0 计数键不算种/键数即种数量级无关+listeningDays 空集 nil/只听今天跨度 1/首条 5 天前跨度 6 两端含/中间断档不截断(与 streakDays 断档即止同面反证)+dailyAverage days 0 归 0/7÷2 floor 3/8÷2 恰 4+三面联动今昨两日跨度 2 两种 3 次日均 1/calendar 固定时区钉日界;烟测尾窗 232-overview 承接 231-records-restored marker(双门分离铁律不吃前一窗 ack,retries 3840 深锚):种子三面分家——跨度腿复用 228 的 harnessSeedTrend(今昨两日各一枚合成条目,真历史快照 harness_trend_capture 键 restore 原样写回;直写 storageKey 绕 record 的 isPaused 门零旗子副作用,170 烘焙凭据安全门不冲突),曲种与日均腿走内存 playCounts 整库替换(23-recap 同门:private(set) 镜像视图侧不可写由模型 harnessSeedOverviewTally 代写,harnessRestoreOverviewTally 镜像写回,免挂流纯种子态零网络腿),呈现态归零+Restore 幂等前置(窗崩在 restore 前残留的合成库也被清回),harnessOverviewOutcome 三真源形状判定 Out=ov:d2u2a1(跨度 2/曲种 2/日均 1——零命 ov:d0u0a0/单日跨度 ov:d1*/曲种粘连 ov:*u1a2 三态全排除;判值不判具体日月,跨日界免疫),拍1 fire「ovshot」证 Out=ov:d2u2a1,拍2 harnessSeedTrendOne 摘昨日重种单枚+曲种缩一枚集中 2 次 fire「ovone」证 Out=ov:d1u1a2(跨度 1/曲种 1/日均 2 跟随非粘连;fire 消费同门 Fired 回显后同刻清空),还原 harnessRestoreTrend 写回真历史+曲种镜像写回+三键清零 allCleared 断言→232-overview-restored marker;overview 三 marker 进 runner 白名单两处(names= 与 !=);TestHarness runSmokeChain 尾部 overviewProbe 3s cadence 并列挂接(startIfRequested/runSmokeChain 双签名同扩 overviewProbe 参数);链尾 finishSmoke 由 231 移交 232(摘调用不是写注释,grep 14 处=1 链尾+13 parking 兜底);账本补 232 新条目
- 233 首听日期——ListenStats.firstListen(history:) 最早一条播放时间戳(逐条 startOfDay 取 min,空集 nil;与 231 busiestDay 的「最高单日计数」相对——本函数求最早首次不看计数,与 228 streakDays 的「从今天回溯」也相对——本函数吃全史起点)落 CatalogModels.swift ListenStats;模型面 MusicPlayerModel.listenStatsFirstListen 与统计页同真源;UI=LibraryStatsPage StatsRecordCard 首听第三行(「yyyy年M月d日」Calendar 反推,recordText(_:unit:) 扩 .year 形态,空集「暂无纪录」);core 钉测 firstListenChecks(注册 CorePlaybackTests 调度 163 行)多面:空集 nil/单枚落当日/多枚取最早/跨年历史/与 busiestDay 同源不粘连/calendar 固定时区钉日界;烟测尾窗 233-firstlisten 承接 232-overview-restored marker(双门分离铁律不吃前一窗 ack,retries 3840 深锚):种子复用 228 的 harnessSeedTrend(今昨两日各一枚合成条目,firstListen 最早一条=昨天,真历史快照 harness_trend_capture 键 restore 原样写回,免挂流纯种子态零网络腿),呈现态归零+Restore 幂等前置(窗崩在 restore 前残留的合成库也被清回),harnessFirstListenOutcome 真源形状判定 Out=fl:跨天数(拍1 fire「flshot」判 fl:1——零命 fl:none/真历史污染 fl:d2+ 两态全排除,判值不判具体日期跨日界免疫;拍2 harnessSeedTrendOne 摘昨日重种单枚 fire「flone」判 fl:0 首听=今天跟随非粘连;fire 消费同门 Fired 回显后同刻清空),还原 harnessRestoreTrend 写回真历史+firstListen 三键清零 allCleared 断言→233-firstlisten-restored marker;附修 5a785f4 提交 blob 5489 塌方(harnessRecordsOutcome switch 吞 default+双大括号,CI 49726657713 红链)由本提交回写;firstlisten 三 marker 进 runner 白名单两处(names= 与 !=);TestHarness runSmokeChain 尾部 firstListenProbe 3s cadence 并列挂接(startIfRequested/runSmokeChain 双签名同扩 firstListenProbe 参数);链尾 finishSmoke 由 232 移交 233(摘调用不是写注释,grep 14 处=1 链尾+13 parking 兜底);账本补 233 新条目
- 234 最常听专辑——ListenStats.topAlbums(_ tally:albums:) bvid→专辑名解析后按专辑聚合播放计数(同专辑多首折叠进一个桶;与 topArtists 同契约——解析走 bvid→album 映射,曲库不认识的 bvid 不落位也不进「未知专辑」桶;最重在前,并列按专辑名排序保跨启动确定序)落 CatalogModels.swift ListenStats;模型面 MusicPlayerModel.listenStatsAlbums 与统计页同真源(libraryTracks 投影 bvid→album map);UI=LibraryStatsPage 专辑折叠榜(StatsAlbumRow 行卡+分隔线,与艺人榜同门同契约的折叠榜,空集不挂卡);core 钉测 topAlbumsChecks(注册 CorePlaybackTests 调度 164 行)多面:同专辑多首折叠计数加总/最重在前/并列按名升序/未解析 bvid 不进未知桶/零计数不算/空 tally 空表全空;烟测尾窗 234-albums 承接 233-firstlisten-restored marker(双门分离铁律不吃前一窗 ack,retries 3840 深锚):种子合成库三行双专辑(BV1FT30ABa0/a1=Alpha、BV1FT30ABb0=Beta,letters 同门 fixture 快照 setLibrary persist:false 不落盘,libraryBeforeFixture 幂等捕获——窗崩在 restore 前残留的合成库也被还原写回)+ playCounts 整库替换走 232 门(镜像 private(set) 视图侧不可写由模型代写,a0:3+a1:2 折 Alpha 顶 5、b0:1 折 Beta),呈现态归零+Restore 幂等前置(计数镜像 mirrorCounts 先捕获),harnessAlbumsOutcome 形状判定「桶数:顶桶计数」(拍1 fire「abshot」判 ab:2:5——零命 ab:0:0/单桶折叠 ab:1:*/计数粘连三态全排除;拍2 harnessSeedAlbumsOne 摘 Beta 缩单桶 playCounts 只留 a0:2 fire「abone」判 ab:1:2 跟随非粘连;fire 消费同门 Fired 回显后同刻清空),还原 harnessRestoreAlbumsFixture 库快照写回+计数镜像写回+albums 三键清零 allCleared 断言→234-albums-restored marker(本窗免挂流纯种子态零网络腿);albums 三 marker 进 runner 白名单两处(names= 与 !=);TestHarness runSmokeChain 尾部 albumsProbe 3s cadence 并列挂接(startIfRequested/runSmokeChain 双签名同扩 albumsProbe 参数);链尾 finishSmoke 由 233 移交 234(摘调用不是写注释,grep 14 处=1 链尾+13 parking 兜底);账本补 234 新条目
- 235 收听次数分布——ListenStats.countBuckets(_ tally:) 四桶计数分布(每桶数「曲目种数」不数次数:1次/2次/3-5次/6+次各多少曲,零计数键不算种,空集 [0,0,0,0];与 topTracks 的「逐曲计数排行」相对——本函数把计数本身聚成四档看分布形状,纯 tally 域零日界零 calendar 注入)落 CatalogModels.swift ListenStats;模型面 MusicPlayerModel.listenStatsCountBuckets 与统计页同真源;UI=LibraryStatsPage StatsCountBucketsCard 四档分布卡(卡挂专辑榜与 top-rows 之间);core 钉测 countBucketsChecks(注册 CorePlaybackTests 调度 165 行)多面:五键种子四桶各落其位/空集全零/零计数键不算种/恰 2 单桶/恰 3 过 2/3 门落 3-5/恰 5 留 3-5 且 6 过门进 6+/高尾 6 与 7 折同桶/巨数 999 仍单曲一桶;烟测尾窗 235-count 承接 234-albums-restored marker(双门分离铁律不吃前一窗 ack,retries 3840 深锚):种子 playCounts 五键整库替换走 232 门(镜像 private(set) 视图侧不可写由模型 harnessSeedCountTally 代写,a0:1/a1:2/a2:3/a3:3/a4:6→桶 [1,1,2,1]),呈现态归零+Restore 幂等前置(mirrorCounts 先捕获,窗崩残留也被还原写回),harnessCountOutcome 形状判定四桶「1:1:2:1」(拍1 fire「cbshot」判 cb:1:1:2:1——零命 cb:0:0:0:0/粘连三态全排除;拍2 harnessSeedCountOne 缩两键 a0:1/a1:2 fire「cbone」判 cb:1:1:0:0 高两桶清零跟随非粘连;fire 消费同门 Fired 回显后同刻清空),还原 harnessRestoreCountTally 镜像写回+三键清零 allCleared 断言→235-count-restored marker(本窗免挂流纯种子态零网络腿);count 三 marker 进 runner 白名单两处(names= 与 !=);TestHarness runSmokeChain 尾部 countBucketsProbe 3s cadence 并列挂接(startIfRequested/runSmokeChain 双签名同扩 countBucketsProbe 参数);链尾 finishSmoke 由 234 移交 235(摘调用不是写注释,grep 14 处=1 链尾+13 parking 兜底);账本补 235 新条目
- 236 最近收听——ListenStats.lastListen(history:calendar:) 全史最新一条播放时间戳(逐条 startOfDay 取 max,空集 nil;与 233 firstListen 的「最早一条」同构镜像——同吃全史,一个取起点一个取终点;与 231 busiestDay 的「最高单日计数」相对——本函数只看时点不看计数)落 CatalogModels.swift ListenStats;模型面 MusicPlayerModel.listenStatsLastListen 与统计页同真源;UI=LibraryStatsPage StatsRecordCard 末听第四行(recordText(_:unit:) .year 形态复用,「yyyy年M月d日」Calendar 反推,空集「暂无纪录」);core 钉测 lastListenChecks(注册 CorePlaybackTests 调度 166 行)多面:空集 nil/单枚 23 时仍落当日/多键取最新/同日两枚折叠取同格/日界边界(15日23时 vs 16日0时取 16——233 取 15 的镜像)/三窗散布首末对照(同史 lastListen 与 firstListen 双测非粘连);烟测尾窗 236-lastlisten 承接 235-count-restored marker(双门分离铁律不吃前一窗 ack,retries 3840 深锚):种子复用 228 的 harnessSeedTrend(今昨两日各一枚合成条目,lastListen=最新一条=今天),呈现态归零+Restore 幂等前置(harnessRestoreTrend 先净零),harnessLastListenOutcome 差天数形状判定 Out=ll:N(拍1 fire「llshot」判 ll:0——零命 ll:none/真历史污染 ll:d1+ 两态全排除,判值不判具体日期跨日界免疫;拍2 harnessSeedTrendYesterday 摘今天重种仅昨天 fire「llone」判 ll:1 跟随非粘连;fire 消费同门 Fired 回显后同刻清空),还原 harnessRestoreTrend 写回真历史+lastListen 三键清零 allCleared 断言→236-lastlisten-restored marker(本窗免挂流纯种子态零网络腿);lastlisten 三 marker 进 runner 白名单两处(names= 与 !=);TestHarness runSmokeChain 尾部 lastListenProbe 3s cadence 并列挂接(startIfRequested/runSmokeChain 双签名同扩 lastListenProbe 参数);链尾 finishSmoke 由 235 移交 236(摘调用不是写注释,grep 14 处=1 链尾+13 parking 兜底);账本补 236 新条目
- 237 最长空窗——ListenStats.longestGapDays(history:today:calendar:) 全史最长连续无收听天数(history 与 hourHistogram 同源同契约 bvid→最近播放戳,逐键 startOfDay 去重升序后取 max(尾段 today−last,相邻差−1),空集 nil;与 228 streakDays 的「从今天回溯断档即止」互为负像——streak 数连续收听天数断档即止,本函数数最长断档不看最近;与 233/236 firstListen/lastListen 的「只看时点」也相对——本函数看间隔不看端点)落 CatalogModels.swift ListenStats;模型面 MusicPlayerModel.listenStatsLongestGap 与统计页同真源;UI=LibraryStatsPage StatsRecordCard 最长空窗第五行(hourglass「N 天」,空集不挂行,日期行同骨架值改天数);core 钉测 longestGapChecks(注册 CorePlaybackTests 调度 167 行)多面:空集 nil/单枚落当日 0/尾段空窗(11日→16日=5)/中段空窗(13日→16日=2)/中尾取大(8→10→16 中1尾6 取6)/散布 max(首尾窗,内窗)=3/同史与 firstListen 同源不粘连双测/日界边界(15日23时+16日0时 相邻零空窗);烟测尾窗 237-gap 承接 236-lastlisten-restored marker(双门分离铁律不吃前一窗 ack,retries 3840 深锚):种子复用 228 的 harnessSeedTrend(今昨相邻两枚,今天有收听空窗 0,真历史快照 harness_trend_capture 键 restore 原样写回,免挂流纯种子态零网络腿),呈现态归零+Restore 幂等前置,harnessGapOutcome 真源形状判定 Out=gap:跨天数(拍1 fire「gpshot」判 gap:0——零命 gap:none/真历史污染 gap:d1+ 两态全排除,判值不判具体日期跨日界免疫;拍2 harnessSeedTrendYesterday 摘今天重种仅昨天 fire「gpone」判 gap:1 尾段跟随非粘连;fire 消费同门 Fired 回显后同刻清空),还原 harnessRestoreTrend 写回真历史+gap 三键清零 allCleared 断言→237-gap-restored marker(本窗免挂流纯种子态零网络腿);gap 三 marker 进 runner 白名单两处(names= 与 !=);TestHarness runSmokeChain 尾部 gapProbe 3s cadence 并列挂接(startIfRequested/runSmokeChain 双签名同扩 gapProbe 参数);链尾 finishSmoke 由 236 移交 237(摘调用不是写注释,grep 14 处=1 链尾+13 parking 兜底);账本补 237 新条目
- 238 最长连听——ListenStats.longestStreakDays(history:calendar:) 全史最长连续有收听天数(history 与 hourHistogram 同源同契约 bvid→最近播放戳,逐键 startOfDay 去重升序后扫连续段取最长,空集 nil;与 228 streakDays 的「从今天回溯断档即止」相对——streak 数当前连击吃今天,本函数吃全史极值不看今天故无 today 注入;与 237 longestGapDays 的「最长无收听」互为镜像——一个数断档一个数连续)落 CatalogModels.swift ListenStats;模型面 MusicPlayerModel.listenStatsLongestStreak 与统计页同真源;UI=LibraryStatsPage StatsRecordCard 最长连听第六行(flame「N 天」,空集不挂行,日期行同骨架值改天数);core 钉测 longestStreakChecks(注册 CorePlaybackTests 调度 168 行)多面:空集 nil/单枚落当日 1/单枚历史日 1/相邻两日 2/断档只算段 1/长段 5/散布取最长 2/同日两枚折一天 1/日界边界(15日23时+16日0时 相邻 2);烟测尾窗 238-streak 承接 237-gap-restored marker(双门分离铁律不吃前一窗 ack,retries 3840 深锚):种子复用 228 的 harnessSeedTrend(今昨相邻两枚,最长连击=2,真历史快照 harness_trend_capture 键 restore 原样写回,免挂流纯种子态零网络腿),呈现态归零+Restore 幂等前置,harnessStreakOutcome 真源形状判定 Out=streak:跨天数(拍1 fire「stshot」判 streak:2——零命 streak:none/真历史污染 streak:1+ 两态全排除,判值不判具体日期跨日界免疫;拍2 harnessSeedTrendYesterday 摘今天重种仅昨天 fire「stone」判 streak:1 尾段跟随非粘连;fire 消费同门 Fired 回显后同刻清空),还原 harnessRestoreTrend 写回真历史+streak 三键清零 allCleared 断言→238-streak-restored marker(本窗免挂流纯种子态零网络腿);streak 三 marker 进 runner 白名单两处(names= 与 !=);TestHarness runSmokeChain 尾部 streakProbe 3s cadence 并列挂接(startIfRequested/runSmokeChain 双签名同扩 streakProbe 参数);链尾 finishSmoke 由 237 移交 238(摘调用不是写注释,grep 14 处=1 链尾+13 parking 兜底);账本补 238 新条目
- 239 订阅UP主新投稿检查轮——ArtistSubscription(Codable Equatable:名字主键+mid+lastSeenBvids 水位快照)落 CatalogModels.swift:1009+LocalArtistSubscriptionStore(CatalogModels.swift:1016 UserDefaults 名字主键 store:upsert/subscription 读取,检查轮只按 LocalFollowedArtistStore 关注集合过滤,已取关的订阅靠过滤不删快照——重关注水位连续);ArtistNewPostPlan.delta 纯函数(PlaybackState.swift:2295,seenCapacity=50 水位上限防无界):首拍(水位空)只登记不通知、增量行序=接口 pubdate 序不重排、updatedSeen=本轮行前缀快照、ArtistNewPostDelta Equatable(PlaybackState.swift:2290);模型面 MusicPlayerModel.refreshSubscriptionPosts(MusicPlayerModel.swift:3991,re-entrancy 门+前台检查轮):逐关注艺人(稳定排序)一页 pubdate 投稿对水位,新增聚合一条系统通知(1 行报「新投稿:标题」、多行报「发布了 N 个新投稿:」+前三标题顿号连接),风控/网络静默跳过(通知是增强面非数据面);-autoSmoke/-autoTest 豁免(170 安全门:烟/测进程不真发通知不写水位);快照两条进路:toggleFollowedArtist 加关注侧 resolveSubscriptionMid searchUsers 补录(fire-and-forget,失败下次检查轮再补)+SpaceVideosView 自解析点只给已关注艺人补 (name, mid)(MusicSearchView.swift:1409,盖全部调用面);scenePhase .active 挂检查轮(YouTubeMusicApp.swift);DownloadNotifier.post 加 title 默认值(AudioCache.swift:217,既有下载回执零改动);core 钉测 artistNewPostChecks 六钉(注册 CorePlaybackTests 调度 191 行,本体 7380):首拍只登记空通知/空喂空水位/差集行序=接口序/全见过空增/部分见过只报新行/水位 59 折 50;合入后即修:空行集不动水位——try? 归空/风控空成功/零投稿三态同形状不可分,guard !rows.isEmpty 才碰水位,否则瞬时失败清空水位、下一轮真投稿被首拍登记语义静默吞(gaia 空成功同门教训);通知是系统面烟测拍不到——本特性无尾窗,验证全靠 core 钉测;账本补 239 新条目
- 240 订阅新投稿通知点按直达——系统通知点按把 userInfo 解析成路由直驶艺人投稿 sheet:NewPostTapRoute.parse 纯函数(PlaybackState.swift:2314,nameKey=newPostArtistName/midKey=newPostArtistMid,与 artistNewPostChecks 同域钉测)形状容差——名字缺失/空一律 nil(点按无落点静默,通知是增强面非数据面)、mid 双形状 NSNumber 直投+String 漂移(UInt64(s) 解析,垃圾串归 nil mid 保留名字,spaceVideos 的 self-resolve 腿按名补齐,绝不猜 0)、无关袋/nil 袋静默;运行时壳住 QuickActions.swift NewPostTapRoute extension(QuickActionRoute 同族双门:notification Name+pending 落袋+@MainActor deliver 袋+post 热路径、@MainActor consumePending(into:) 消费即清直驶 player.presentedSheet=.spaceVideos(name,mid);delegate 先醒落袋发 NotificationCenter 热路径即时消费,冷启动/前台化 scenePhase .active 补刀);NewPostTapDelegate(UNUserNotificationCenterDelegate)didReceive parse→Task @MainActor deliver、willPresent 显式 [] 保持 222/239 前台姿态(前台反馈面是 toast,装 delegate 不引入前台横幅,不实现 willPresent 默认行为随系统漂移写死才稳);YouTubeMusicApp.init 装 delegate(182 注册时序铁律:必须赶在首个通知命中前,init 是 SwiftUI 侧最早的锚)+.onReceive(NewPostTapRoute.notification) 即时消费;DownloadNotifier.post 加 userInfo 默认空袋参数(AudioCache.swift,既有下载回执调用侧零改动),239 通知位点注入 (nameKey: name, midKey: record.mid) 袋;core 钉测 newPostTapChecks 八面(注册 CorePlaybackTests 调度 192 行,本体 7412):无名字袋 nil/空名 nil/字符串 mid 解析/垃圾 mid 保留名字/仅名字袋留自解析腿/空袋 nil/nil 袋 nil/NSNumber 直投;烟测尾窗 240-tap 承接 238-streak-restored marker(双门分离铁律不吃前一窗 ack,retries 3840 深锚):免挂流纯种子态零网络腿(mid 给死 42 免 self-resolve),呈现态残留归零防御前置,拍1 pending 直落袋+consumePending 证 spaceVideos-SeedArtist-42 路由落点(系统点按事件真机才能触发,烟窗打 delegate 解析后的下游同链 pending→consume),拍2 二次消费空 pending 早退呈现面不动(消费即清),还原 sheet 归零净零→240-tap-restored marker;tap 三 marker 进 runner 白名单两处(names= 与 !=);TestHarness runSmokeChain 尾部 newPostTapProbe 3s cadence 并列挂接(startIfRequested/runSmokeChain 双签名同扩 newPostTapProbe 参数);链尾 finishSmoke 由 238 移交 240(摘调用不是写注释,grep 14 处=1 链尾+13 parking 兜底);账本补 240 新条目
- 241 专辑收藏——LocalLikedAlbumStore(CatalogModels.swift:712,UserDefaults storageKey "local_liked_albums"):isLiked/upserting(trim 空串惰性返回、非空才 upsert、最新在前、首元素恰等于 trim 值 no-op 防重复写)/removing/likedNames(过滤空串)/toggle(返回 !wasLiked,仅 updated != names 才落盘)/clearAll;模型面 MusicPlayerModel.toggleLikedAlbum(:4056,@discardableResult 公开方法=烟测合法写路径):toggle store→刷 likedAlbumNames 镜像→note「album like favored …」;likedAlbumNames private(set) 镜像(:4278,init 播种 LocalLikedAlbumStore.likedNames());UI=LibraryAlbumsPage 已收藏 Section(heart.fill 图标 LibraryGroupRow,计数 counts[liked] ?? 0,空集不挂 Section;原 ForEach 包 Section {} 保 List 形状;空态条件放宽 groups.isEmpty && likedAlbumNames.isEmpty——专辑可被删但收藏偏好须存活)+AlbumDetailView 心形胶囊(加入队列之后:contains ? heart.fill/已收藏 : heart/收藏,monochrome .primary + .background(.quaternary, in: Capsule()) 同族习语;不因 indices.isEmpty 禁用——收藏是耐久偏好不随专辑离库消失);core 钉测 likedAlbumChecks 16 面(注册 CorePlaybackTests 调度 85-86 行):全新未收/首翻收藏/持久化/二翻取消/空白惰性/纯空白惰性/惰性不落行/["七里香","范特西"] 收藏序→["范特西","七里香"]/再收上浮→["七里香","范特西"]/upserting 空白惰性/首行 no-op/removing 缺席 no-op/"  告白气球  " trim/坏读过滤(defaults.set(["","X"])→likedNames==["X"]);套件 coretest.likedalbums+defer removePersistentDomain(期望全 String 数组,避可选元组裸 == 陷阱);烟测尾窗 241-album 承接 240-tap-restored marker(双门分离铁律不吃前一窗 ack,retries 3840 深锚):纯本地存储域免挂流零网络腿,残留防御 presentedSheet 归零前置+跨 launch 残留逐名 toggleLikedAlbum 摘净(直呼 store clearAll 会留镜像脏——镜像必须走模型方法),拍1 收 SeedAlbum 判 favored=true && likedAlbumNames==["SeedAlbum"] 恰单行,拍2 再翻判 refavored=false && 快照回空(取消不残留),还原镜像+存储读侧双空 allCleared 断言→241-album-restored marker;album 三 marker 进 runner 白名单两处(names= 与 !=);TestHarness runSmokeChain 尾部 likedAlbumProbe 3s cadence 并列挂接(startIfRequested/runSmokeChain 双签名同扩 likedAlbumProbe 参数);链尾 finishSmoke 由 240 移交 241(摘调用不是写注释);账本补 241 新条目
- 226 统计 CSV 导出——StatsCSV 纯函数族(field(_:) 单字段转义:含逗号/引号/回车/换行才引号包裹+内部引号翻倍,CJK 原样不 trim,plain 直出;document(rows:) 首行表头「标题,艺人,播放次数,BV号」+余行按入参序,列序固定 plays 数字直出,排序职责留 ListenStats.topTracks)+MusicPlayerModel.statsCSVText(listenStatsAllRows 同真源——计数/题名艺人解析/行序计数降序与统计页逐行同链,回退题名 bvid 前 12 字,序列化交 StatsCSV);UI=LibraryStatsPage .toolbar 导出 CSV ShareLink(文本经系统分享面板出去,与艺人/专辑分享卡同门,空记录也有表头一行),core 钉测 statsCSVChecks(plain 直出/引号翻转/逗号包裹/换行回车同裹/CJK 原样/空表头独行/多行序齐/plays 直出),注册 CorePlaybackTests 调度 156 行;烟测尾窗 226-csv 承接 225-lyrics-restored marker(双门分离铁律不吃前一窗 ack,retries 3840 深锚):种子 harnessSeedCSV 覆盖赋值两枚合成计数(3/1 两档差分直入内存 playCounts——不落 LocalPlayCounter:UserDefaults 写入会进播放同步上报链,烘焙凭据下探针变真账号写操作,170 安全门同因;bvid 合成 12 字不在曲库→题名走回退/艺人空,CSV 行形状完全确定;覆盖非 += 防窗崩复跑叠加红链),拍1 fire「csvplain」证 Out 含「BV1FT30CSVa1,,3,BV1FT30CSVa1」行(题名回退前 12 字+艺人空位+计数 3+bvid 直出),拍2 fire「csvesc」证 Out 含「BV1FT30CSVb2,,1,BV1FT30CSVb2」行(计数 1 档差分——换曲跟随非粘连),还原 harnessRestoreCSV 摘两枚合成计数+三键清零 allCleared 断言→restored marker(免挂流纯种子态);csv marker 进 runner 白名单两处(names= 与 !=);链尾 finishSmoke 由 225 移交 226(摘调用不是写注释,225-lyrics-restored 后区间 grep 无 finishSmoke);账本补 226 新条目
- 218 收藏夹订阅同步管理页——PlaybackState.FavSyncRow(fid+playlistName+syncedText+listExists)+favSyncRows(bindings:playlistNames:now:)(订阅绑定 store 真源×歌单名集只供存在旗,歌单消失的绑定照列——解绑是本页自己的动作非数据丢失,码点序按歌单名排 tie 落 fid,注入 now 免时钟)+favSyncRelativeText(粗桶相对戳:从未同步/刚刚/N 分钟前/N 小时前/N 天前/超月很久未同步,60s 边界落开侧)+favSyncsTitle(空集无·N 后缀,同族别名门面),core 钉测 favSyncChecks(空集零行/歌单消失照列/混合键拉丁前 CJK 同名 tie 落 fid/桶边界 60s 开侧/标题双态);LibraryView 曲库菜单加「收藏夹同步」行+FavSyncsPage(行=歌单名+相对同步时间,swipe 取消订阅走 removeFavSubscription 真路径,空态 ContentUnavailableView);MusicPlayerModel harness 三键 harnessFavSyncFire(火种 fid)/harnessFavSyncOut/harnessFavSyncFired+种清两键 harnessSeedFavSyncs/harnessClearFavSyncs(直落 LocalFavSubStore);烟测尾窗 218-favsyncs 承接 217 restored marker(双门分离铁律不吃前一窗 ack):harnessClearFavSyncs 归零订阅落盘防跨 launch 残留,拍1 种 fidA=RzAlpha,fidB=RzBravo+建两同名探针歌单开页面证 Out「RzAlpha:刚刚:1|RzBravo:刚刚:1」免挂流三元组,拍2 fire fidA 证真路径解绑 Fired 回显+Out 收缩只剩 RzBravo+fireCleared,还原关 sheet+store 清空+删两探针歌单+三键清零 allCleared;三 marker 进 runner 白名单两处(names= 与 !=);217 链尾 finishSmoke 移交 218;账本补 218 新条目
- 217 歌单页拖动重排——PlaybackState.playlistPageDisplayOrder(names:pinned:order:)(未分组区自由行=置顶锁顶+存储序着装,死序项剔除/首槽胜出/重复项折叠)+playlistPageMovedOrder(基于 onMove 原空间目的地语义复用 moved 助手做插入位回算,置顶名永不入自由序),钉测 playlistPageReorderChecks 14 面(基础序保持/存储序着装/死项剔除/首槽胜出/重复折叠/置顶不进自由序/空页/尾部边界 from2to4/往返稳定/头边界 to1/置顶源惯性/落入锁顶区惯性/同槽惯性/源·目的地越界与负源惯性+空页惯性);MusicPlayerModel playlistPageOrder UserDefaults 持久块+reorderPlaylistPage(拒绝分支 refreshPlaylists 回弹 List 重 diff 行面回正+note)+persistPlaylistPageOrder+resetPlaylistPageOrder+deletePlaylist 清理+renamePlaylist 携带存储序;PlaylistViews isReordering 排序钮(editMode 注入+<2 行禁用)+未分组 Section ForEach(display)+onMove 走 reorderPlaylistPage 真路径;PlayerSheet .playlistsPage(#if DEBUG)+MusicHomeView sheetContent dispatch;harness 三键 harnessReorderFire/Out/Fired+harnessClearReorder;烟测尾窗 217-reorder 承接 216 restored marker:harnessClearReorder 归零页序落盘+探针歌单摘钉防跨 launch 残留,拍1 种 RzAlpha/RzBravo 开页面证 Out 相对序 Alpha 在 Bravo 前(页面既有歌单混入,判据走相对序不做全串等值),拍2 fire 下标由 Out 成员位次现算「iA|iB+1」证真路径翻转+Fired 回显+fireCleared,还原删探针歌单+页序归零+三键清零;216 从 finishSmoke 链尾移交 217

- 早期补记(无 feat 编号) 队列另存为歌单(saveQueueAsPlaylist 住 MusicPlayerModel:空名/空队列双门,LocalPlaylistStore.create 后按 queuePlaybackOrder 落盘——乱序队列照播放序写入,返回 addTracksToPlaylist 去重后的实加计数;UI=QueueView 另存为歌单入口;commit fb8195c)
- 早期补记(无 feat 编号) 睡眠定时淡出(PlaybackState.sleepFadeSpan=30s+fadeVolume(secondsRemaining:fadeSpan:) 线性 ramp 纯函数与 crossfade 同源,睡眠定时器 tick 剩余<=30s 起 players 音量按剩余时间线性压到静音;UI=队列曲目菜单末行「睡眠定时器」moon.zzz;钉测 CorePlaybackTests 跨度外恒 1/半程半响度/ramp 线性三面;commit c0891ef)

- ①指令 喜欢列表与B站like拉齐·回删(LocalLikeStore 同步账本 syncedKey:markSynced 记 push .ok 回执与远端确认行,dropSynced 本地取消点赞同步摘账——孤儿账目会在下次回删误摘重新喜欢的行;回删纯函数 reconciling(remote:into:synced:)=账本在内而远端缺席才摘,待补推腿(未同步成功)不进账本永不误摘,空串条目照 merging 防御语义剔除;落盘口 reconcileRemote=mergeRemote 语义后按账本回删+账本收口(旧账∪远端行)∩保留行;截断门住 refreshLikedFromBilibili:total>0 且行数≥total 且非空才回删——分页被顶棚/风控截断降级纯合并,行数为 0 不回删(gaia 空成功教训:空数组合法 decode 恰是降级信号),每页 20 行最多 10 页(200 首)第一版顶棚;autoSmoke/autoTest 豁免后台回删砸种子断言;触发点=喜欢的歌曲页进场,未登录/凭据过期 needLogin 静默收场零打扰;钉测 likedReconcileChecks 十面:账本确认缺席摘/待补推不摘/账本行远端丢弃照摘/脏输入空串剔除+账本正常/落盘往返(idempotent 重跑 no-op)/dropSynced 未记账惰性+记账行摘除账本清空)

- ~~account B站 nav 解码三件套~~ 已实现(feat 112 账号页,x/web-interface/nav 账户域消费)
- ~~fav 账号收藏夹 picker(导入收藏夹选 B 站文件夹)~~ 已实现(FavFolderPickerSheet,LibraryCollections.swift)
- ~~history 播放历史日/周/月聚合粒度~~ 已实现(feat 110,LocalPlayHistory.groups granularity)
- ~~home 继续播放行~~ 已整体移除(音乐类 app 不应记住播放位置;store/首页 shelf/烟测窗/钉测全链摘净,140 跳过片头同步改为一次性 start-position 政策)
- ~~queue 队列自动排序(标题/艺人/时长)~~ 已实现(feat 108,sortQueue(by:))
~~danmaku 弹幕高能条 / 发送行色板与滚动模式 / 抽屉发送行~~ 已随弹幕族整体移除(见拒绝清单)
- ~~bilibili 关注 UP主(relation/modify)~~ 已实现(feat 106,BiliDirect.relationModify+胶囊)
- ~~comments 发表评论+楼中楼回复 / 评论点赞~~ 已实现(feat 103 发表评论与楼中楼回复 / feat 101 评论点赞)
- ~~playlist 歌单详情开始电台~~ 已随电台族砍除(b3d91d5;102 面)
- ~~player 播放菜单开始电台~~ 已随电台族砍除(b3d91d5;播放页电台入口+种子电台删,supermix 种子 related: radioBvids 保留)

### 无编号早期纪元

- B站直搜(wbi 签名 BiliDirectClient)+ 直搜 sheet + gaia v_voucher 降级老接口
- 搜索行点播/入队链、流媒体行均衡器标记、~~分享 sheet 捕获~~(已随 61ab5fa 分享收缩删除)
- 视频详情卡(owner/stats)+ fetch verdict、up-next strip
- 评论 sheet / 楼中楼展开 / 自动翻页 / 排序 chips
- live search suggestions、infinite scroll、搜索 sort chips
- 搜索页热门榜(综合热门/入站必刷两块已砍)/ 榜单排序 chips / ~~最新投稿子分区 chips~~(无入口删除,时长过滤保留)
- UP主搜索 leg、UP主投稿 sheet、相关推荐 Radio
- 分P sheet、合集 season sheet
- 下一首播放(插播+移位)、自动连播 dislike 门禁(队列菜单/通用「开始电台」入口已随电台族砍除,b3d91d5)
- 播放失败自动跳过(备用 CDN 用尽续队列+三首熔断)、清除接下来播放
- 歌单备份 JSON、歌单云备份(worker 单槽)
- 暂停观看历史
- 锁屏点赞 MPFeedbackCommand、进度条拖动预览、封面左右滑切歌、封面长按倍速
- 音质选择 320K/192K/64K、视频屏幕常亮、耳机拔出自动暂停、视频横屏旋转+横屏舞台
- Spotlight 系统搜索续播、快捷指令入口 PlayMusicIntent
- WidgetKit 快捷入口、锁屏/灵动岛 Live Activity、氛围背景、主屏快捷动作、歌曲分享卡片
- 歌词翻译+开关、远程曲目译文、曲库 sheet(三排序/搜索/仅收藏)
- 数据节省、从头播放、音视频切换、历史单条删除
- ~~电台收藏、曲库电台开始电台~~ 已随电台族砍除(b3d91d5;LocalStorageRadio 删);运行态仅剩首页接续指示行(接续链保留面)
- 沉浸式歌词、回顾 Recap、回顾分享卡、超级混音 Supermix
- 播放历史独立页+分区头+标题/封面快照+孤儿行点按+页内搜索+按歌手匹配
- 最近搜索快照层
- 外观深浅色三态切换、外观重着色、浅色模式 sheet 重涂
- iPad split 双栏布局
- 图4 根架构(底部 tab 栏+常驻 mini player)、播放页 YTM 骨架、队列行菜单(加入队列/睡眠定时器/脊柱重排)
- mini player 迁 tab 内容 safeAreaInset

---

## 二、已拒绝(带判死理由)

| 特性 | 状态 | 判死理由 | 证据 |
|---|---|---|---|
| 弹幕族(基础弹幕层 DanmakuOverlayView+SettingsDrawer+发送行 + 43 关键词屏蔽/44 密度/45 字号/46 设置持久化/48 校时/90 显示区域三档/144 列表面板/168 发送者屏蔽/169 内容合并 + 高能条/发送行色板与滚动模式/抽屉发送行/发弹幕) | 曾实现→整体移除 | 用户裁定砍除五族(屏幕锁定/弹幕显示面/发弹幕/截图/画面滤镜);弹幕是视频追更概念,纯音乐播放器增益弱;UI 三结构+模型加载/发送/设置写入链+解析+本地三 store+17 钉测函数全链摘净,49 画面比例与队列清空保留 | commit 本批 |
| 全屏锁定(feat 89) | 曾实现→整体移除 | 用户裁定砍除;isLocked 会话态+解锁钮+TapPolicy 吞面全链摘净 | commit 本批 |
| 视频画面截图(feat 95) | 曾实现→整体移除 | 用户裁定砍除;captureVideoFrame/capturedFrame/FrameShareOverlay/FrameCapture 命名器/VideoFrameCapture.swift 全链摘净 | commit 本批 |
| 画面调节三档滤镜(feat 91) | 曾实现→整体移除 | 用户裁定砍除;PictureFilter 预设+三 modifier+循环 chip 全链摘净,49 画面比例(fit/fill)保留 | commit 本批 |
| 点踩(无编号:歌曲卡 sheet/播放页菜单/评论 三面 thumbsdown) | 曾实现→整体移除 | 用户裁定砍除;三面剔除删净+点赞保留,点赞面钉测重写全链摘净 | commit 61ab5fa |
| 分享收缩(feat 97 带进度分享?t= + 歌曲卡分享 sheet + 裸链分享项) | 曾实现→部分移除(仅歌曲卡分享 sheet+裸链分享项) | 用户裁定分享面收敛为单项 TrackShareLink;复制链接(94)/歌词分享卡(47)/分享面浏览深链(131)/AppDeepLink(132)保留 | commit 61ab5fa |
| 分享收缩勘误(219 时点考古) | 队列行「复制进度链接」(QueueView 菜单,注释自署 97)+copyTrackLink(_:at:) ?t= 拼接腿仍在且烟测 linkProbe 两拍持续覆盖(带 130s 与 0.5s 落 ?t= 断言)——97 拒绝范围实为播放页歌曲卡分享 sheet 面,?t= 进度链接腿从未随批摘除 | 本行勘误 | 2ab004d 后勘误 |
| 驾驶模式(feat 55) | 曾实现→整体移除 | 用户裁定砍除;DrivingModeView/cover case/菜单按钮/isDrivingPresented 全链摘净,烟测 55 车道整撤,56 ack 重锚 53-buffered-bar | commit 40e7c20 |
| B站热搜榜(feat 134) | 曾实现→整体移除 | 全站热度榜不筛音乐,与音乐软件定位冲突(项目宗旨锚) | commit 69936ec |
| B站投币(feat 141) | 曾实现→整体移除 | 交互意义弱(投币对音乐软件无增益),用户裁定砍除;UI/纯函数/smoke 窗/钉块全链摘净 | commit 本批 |
| 稍后听(feat 64,含 126 import 深链与 129 Siri 入口) | 曾实现→整体移除 | 稍后听是视频/追更概念,纯音乐播放器无此需求;模型/枚举/UI/Widget/Siri/深链/烟测窗/钉测全链摘净 | commit 本批 |
| CarPlay 车机面(feat 114+172-175: 车机列表/搜索/队列面/正在播放收藏钮/收藏钮状态镜像) | 曾实现→整体移除 | 车机场景维护面大(delegate 全文件+场景声明+五特征钉测族)而真实使用价值不抵,用户裁定砍除;delegate/目录折叠/场景声明/消费接线/smoke 窗/钉测全链摘净 | commit 本批 |
| 电台特性族(feat 19/20/21 探针窗+77 艺人页电台+102 歌单电台+148 精选电台+搜索结果电台+播放页种子电台+曲库电台收藏) | 曾实现→整体移除 | 用户裁定电台族整体移除(同 CarPlay 先例);删面=七入口+5 探针窗+4 钉测族,保留接续自动连播链(isRadioOn/extendQueueWithRadio/BiliRelated/首页接续指示行/单曲循环曲终续接);勿再提电台类候选,电台相关=黑名单级 | commit b3d91d5(注意:该提交信息对「100」的编号引用有误,账本 100=CC/AI 字幕当歌词未删,lyricsFace 代码健在) |
| equalizer 均衡器 | 拒绝(选型二轮终局) | 唯一零命中候选,但实现=播放引擎重构,毁 gapless AVQueuePlayer 迁移定案 | feat 160 定谳 |
| YTM credits(贡献者页) | 翻案(feat 69 sweep 判死→feat 208 落地) | 69 时误判「B 站无对等接口」;联合投稿视频 archive/detail.view 的 data.staff[] 即对等数据源,208 已实现 | feat 69 定谳→feat 208 |
| 章节特性(chapters/时间轴导航) | 数据链路判死 | 未登录 view_points 恒空 9/9;desc 时间轴命中 0/9;B站接口需 API UA 而非浏览器 UA | 章节数据源判死记忆 |
| CC 字幕走 worker 出口 | 死路→改道 | worker 出口 412+need_login_subtitle 登录墙;活路=app 直连+SESSDATA(feat 100 已落地) | feat 100 定案 |
| egolite cookie 提取 | 死路→改道 | CDP guard/独占锁/v20 app-bound 三层防护全死;活路=QR 扫码登录 | egolite 记忆 |
| 快捷动作热启动路由 | 死刑→降级落地 | SwiftUI 生命周期无视 scene delegate 换壳(object_getClassName 铁证);已落地冷启动路由+热启动前台化 | 生命周期记忆 |
| gapless 阶段3(真重叠双播放器) | 不做 | 阶段1+2 全绿即达预期;阶段3 成本/风险不值 | gapless 设计记忆 |
| 一切 YouTube 数据源接入 | 宗旨级永久拒绝 | 项目锚:自有数据(worker 承载)+歌曲来源 B站裸连优先;UI 参考 YTM,数据不引 | 项目宗旨记忆 |

二次实现类撞车(feat 69 sweep 定论):分区、歌词分享、sort、信息编辑弱对等——这些候选提出时已实现或对等不足,是「已实现清单」防撞价值的实证。

## 三、选型排重方法论(简版)

1. 选型先查本账本,再 grep 双词根——中英符号两族一起查(如「单曲循环」的实现名是 repeatMode .one)。
2. grep 零命中≠未实现:换 2 组词根复核(播放速度 activePlaybackRate 曾零命中却已实现)。
3. 大规模清点派 Explore 出双清单(已实现/未实现),被拒者只记录+理由,不辩论。
4. 判死一条数据链路必须实证(如 view_points 恒空 9/9 的 curl 实测),不许脑补。
5. 撞车不算失败:撞上的候选直接归档进「已实现」,链接原 feat 编号。
6. 选型耗尽是正常终态,不是失败(feat 146/160 两轮定谳;耗尽后重启先派组件名双清单)。
