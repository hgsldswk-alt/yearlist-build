public enum Tongue: CaseIterable { case zh, en, ja }

public struct Phrase {
    private let zh: String
    private let en: String
    private let ja: String
    public init(_ zh: String, _ en: String, _ ja: String) {
        self.zh = zh
        self.en = en
        self.ja = ja
    }
    public func text(_ language: Tongue) -> String {
        switch language {
        case .zh: return zh
        case .en: return en
        case .ja: return ja
        }
    }
}

public enum Catalog {
    public static let groupIDs = (0..<10).map { "g\($0)" }
    public static let groups = [
        Phrase("读与写", "Books & words", "読む・書く"),
        Phrase("旅行", "Travel", "旅"),
        Phrase("餐桌", "Food", "食"),
        Phrase("艺术", "Art & film", "アート"),
        Phrase("自然", "Outdoors", "自然"),
        Phrase("运动", "Movement", "運動"),
        Phrase("手作", "Making", "ものづくり"),
        Phrase("相聚", "Together", "人との時間"),
        Phrase("学习", "Learning", "学び"),
        Phrase("日常", "Everyday", "暮らし"),
    ]
    public static let prompts = [
        Phrase("读完一本长篇小说", "Finished a long novel", "長編小説を読み切った"),
        Phrase("在旧书店淘到一本书", "Found a book in a secondhand shop", "古書店で一冊見つけた"),
        Phrase("给未来的自己写信", "Wrote to my future self", "未来の自分に手紙を書いた"),
        Phrase("重读童年最爱的故事", "Reread a childhood favorite", "子どもの頃の愛読書を読み返した"),
        Phrase("为朋友挑了一本书", "Picked out a book for a friend", "友人に本を選んだ"),
        Phrase("参加了一次读书会", "Joined a book discussion", "読書会に参加した"),
        Phrase("写下第一首短诗", "Wrote my first short poem", "初めて短い詩を書いた"),
        Phrase("在图书馆坐了一下午", "Spent an afternoon at the library", "図書館で午後を過ごした"),
        Phrase("读了一本陌生领域的书", "Read about an unfamiliar subject", "知らない分野の本を読んだ"),
        Phrase("装订了一本自己的小册子", "Bound my own little book", "自分の小冊子を綴じた"),
        Phrase("独自去了一座陌生城市", "Visited a new city alone", "初めての街を一人で旅した"),
        Phrase("坐慢车看了一路风景", "Took the scenic train", "各駅停車で景色を楽しんだ"),
        Phrase("在海边等到日出", "Watched sunrise by the sea", "海辺で日の出を待った"),
        Phrase("寄出一张明信片", "Mailed a postcard", "絵はがきを送った"),
        Phrase("逛了一次当地早市", "Explored a local morning market", "旅先の朝市を歩いた"),
        Phrase("在山里过夜", "Spent a night in the mountains", "山で一晩過ごした"),
        Phrase("坐船去了一座岛", "Took a boat to an island", "船で島に渡った"),
        Phrase("沿河走到下一座桥", "Followed a river to the next bridge", "川沿いを次の橋まで歩いた"),
        Phrase("带家人故地重游", "Revisited a place with family", "家族と思い出の場所を訪ねた"),
        Phrase("第一次看见雪山", "Saw snowy peaks for the first time", "初めて雪山を見た"),
        Phrase("复刻一道家常菜", "Recreated a family recipe", "実家の味を再現した"),
        Phrase("第一次烤面包", "Baked my first loaf", "初めてパンを焼いた"),
        Phrase("请朋友来家里吃饭", "Had friends over for dinner", "友人を家の食事に招いた"),
        Phrase("尝了一种新水果", "Tried a new fruit", "初めての果物を味わった"),
        Phrase("煮了一锅果酱", "Made a batch of jam", "ジャムを煮た"),
        Phrase("学会手冲咖啡", "Learned pour-over coffee", "ハンドドリップを覚えた"),
        Phrase("和家人一起包饺子", "Made dumplings with family", "家族で餃子を包んだ"),
        Phrase("做了一份野餐便当", "Packed a picnic lunch", "ピクニックのお弁当を作った"),
        Phrase("找到了常去的小店", "Found a favorite local spot", "行きつけの店を見つけた"),
        Phrase("收集了一季的食谱", "Collected a season of recipes", "季節のレシピを集めた"),
        Phrase("看了一场期待已久的展", "Saw a long-awaited exhibition", "念願の展覧会に行った"),
        Phrase("在影院看了一部老电影", "Saw a classic film in a theater", "映画館で名作を観た"),
        Phrase("给街角画了一张速写", "Sketched a street corner", "街角をスケッチした"),
        Phrase("逛了一间小画廊", "Visited a small gallery", "小さな画廊に入った"),
        Phrase("第一次看现场戏剧", "Saw my first play", "初めて舞台を観た"),
        Phrase("学会一段旋律", "Learned a tune", "一曲弾けるようになった"),
        Phrase("参加了露天音乐会", "Went to an outdoor concert", "野外コンサートを楽しんだ"),
        Phrase("拍了一组街头照片", "Shot a street photo series", "街の写真をシリーズで撮った"),
        Phrase("做了一件陶器", "Made a piece of pottery", "陶器を作った"),
        Phrase("在博物馆待到闭馆", "Stayed at a museum until closing", "閉館まで博物館にいた"),
        Phrase("认出一种新的鸟", "Identified a new bird", "新しい鳥の名前を覚えた"),
        Phrase("种子第一次发芽", "Saw my first seed sprout", "育てた種が芽を出した"),
        Phrase("在郊外看星星", "Stargazed in the countryside", "郊外で星を眺めた"),
        Phrase("捡到一块漂亮石头", "Found a beautiful stone", "きれいな石を拾った"),
        Phrase("拍下同一棵树的四季", "Photographed a tree in four seasons", "同じ木の四季を撮った"),
        Phrase("听了一场山雨", "Listened to rain in the hills", "山で雨の音を聞いた"),
        Phrase("沿着海岸徒步", "Hiked along the coast", "海岸沿いを歩いた"),
        Phrase("赶上了花期", "Caught the flowers in bloom", "花の見頃に訪れた"),
        Phrase("看了一次流星雨", "Watched a meteor shower", "流星群を見た"),
        Phrase("第一次露营", "Went camping for the first time", "初めてキャンプした"),
        Phrase("跑完五公里", "Ran five kilometers", "5キロ走った"),
        Phrase("骑车绕湖一周", "Cycled around a lake", "自転車で湖を一周した"),
        Phrase("学会一种新泳姿", "Learned a new swim stroke", "新しい泳ぎ方を覚えた"),
        Phrase("体验室内攀岩", "Tried indoor climbing", "室内クライミングに挑戦した"),
        Phrase("参加一场球赛", "Played in a match", "球技の試合に出た"),
        Phrase("上了一节舞蹈课", "Took a dance class", "ダンスを習った"),
        Phrase("完成一次长距离徒步", "Finished a long hike", "長距離のハイキングを完歩した"),
        Phrase("第一次滑雪", "Tried skiing", "初めてスキーをした"),
        Phrase("练习一个月拉伸", "Stretched for a month", "ひと月ストレッチを続けた"),
        Phrase("带朋友一起晨练", "Exercised with a friend at dawn", "友人と朝の運動をした"),
        Phrase("缝好一件旧衣服", "Mended an old garment", "古着を繕った"),
        Phrase("做了一支香薰蜡烛", "Made a scented candle", "香りのキャンドルを作った"),
        Phrase("冲印喜欢的照片", "Printed favorite photos", "好きな写真をプリントした"),
        Phrase("编织了一条围巾", "Knitted a scarf", "マフラーを編んだ"),
        Phrase("亲手做生日礼物", "Made a birthday present", "誕生日の贈り物を手作りした"),
        Phrase("完成一幅拼图", "Finished a jigsaw puzzle", "ジグソーパズルを完成させた"),
        Phrase("修好一件小家电", "Fixed a small appliance", "小型家電を直した"),
        Phrase("整理旅行剪贴簿", "Made a travel scrapbook", "旅のスクラップ帳を作った"),
        Phrase("做了一枚印章", "Carved a stamp", "はんこを彫った"),
        Phrase("试着调了一瓶香水", "Blended a perfume", "香水を調合した"),
        Phrase("见到久未谋面的老友", "Reunited with an old friend", "久しぶりに旧友と会った"),
        Phrase("听长辈讲小时候的故事", "Heard a family childhood story", "家族の子ども時代の話を聞いた"),
        Phrase("一起拍了全家福", "Took a family portrait", "家族写真を撮った"),
        Phrase("策划一场惊喜", "Planned a surprise", "サプライズを企画した"),
        Phrase("做了一次志愿服务", "Volunteered locally", "ボランティアに参加した"),
        Phrase("和邻居分享食物", "Shared food with a neighbor", "近所におすそ分けした"),
        Phrase("陪朋友搬家", "Helped a friend move", "友人の引っ越しを手伝った"),
        Phrase("开了一场桌游夜", "Hosted a board game night", "ボードゲーム会を開いた"),
        Phrase("向一个人郑重道谢", "Thanked someone in person", "感謝を直接伝えた"),
        Phrase("和家人一起散步", "Took a family walk", "家族と散歩した"),
        Phrase("用外语完成一次对话", "Had a conversation in a new language", "外国語で会話した"),
        Phrase("学完一门线上课程", "Finished an online course", "オンライン講座を修了した"),
        Phrase("独立做完一个小项目", "Finished a solo project", "一人で企画をやり遂げた"),
        Phrase("在大家面前做分享", "Gave a talk", "人前で発表した"),
        Phrase("拿到一项资格证", "Earned a certification", "資格を取った"),
        Phrase("学会剪辑短片", "Learned to edit a short film", "短い動画の編集を覚えた"),
        Phrase("记录一周的声音", "Recorded a week of sounds", "一週間の音を録音した"),
        Phrase("听了一场公开讲座", "Attended a public lecture", "公開講座を聴いた"),
        Phrase("教别人一项技能", "Taught someone a skill", "得意なことを人に教えた"),
        Phrase("写下自己的学习笔记", "Kept a learning notebook", "学びをノートにまとめた"),
        Phrase("为自己布置一个角落", "Made a corner of my own", "自分の居場所を整えた"),
        Phrase("整理了手机相册", "Sorted my photo library", "写真を整理した"),
        Phrase("给阳台添了一盆花", "Added flowers to the balcony", "ベランダに花を飾った"),
        Phrase("在家度过无屏的一天", "Spent a screen-free day at home", "画面を見ずに家で一日過ごした"),
        Phrase("清晨去公园看书", "Read in the park at dawn", "早朝の公園で本を読んだ"),
        Phrase("捐出了闲置物品", "Donated unused things", "使っていない物を寄付した"),
        Phrase("养成记录开销的习惯", "Started tracking expenses", "家計簿をつけ始めた"),
        Phrase("给自己认真做了早餐", "Made myself a special breakfast", "自分のために朝食を作った"),
        Phrase("拍下最喜欢的窗景", "Captured my favorite window view", "好きな窓辺の風景を撮った"),
        Phrase("写完一年的回顾", "Wrote my year in review", "一年の振り返りを書いた"),
    ]
}
