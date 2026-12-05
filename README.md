# ApaTouch

NFCカードをiPhoneにかざすとAPA♪する、非公式のファンメイドアプリです。

Co-authored-by: ChatGPT (GPT-6.2)

**[動作動画（YouTube Shorts）](https://youtube.com/shorts/aa6aSeh-Dmw)**

## Inspired by APA MUSEUM

アパホテルの理念と、それを伝えるアパミュージアムの展示の完成度に感銘を受けたことが、本プロジェクトのきっかけです。

特に、カードをかざすだけで音が鳴る体験型展示が印象に残り、その楽しさを手元のiPhoneでも味わえないかとChatGPTに相談してみたところ、なんかできました。

本物の体験はぜひ [APA MUSEUM](https://www.apahotel.com/museum/makuhari/) で！

## 開発経緯

本アプリはChatGPTとの対話を通じて制作しました。実装や音源生成の詳細は以下をご覧ください。

- [Qiita：NFCカードをタッチするとAPA♪するアプリが気付いたらできてた](https://qiita.com/touta/items/78047d5dfb46bca27748)
- [ChatGPTとの開発会話ログ](https://chatgpt.com/share/6b141d41-213c-83ee-8af1-ab20913427ed)
- [音源解析とフォルマント合成の技術解説](https://chatgpt.com/s/t_6b143f8cbcec81918e203cf82c59ae95)

## ビルド・使い方

`ApaTouch.xcodeproj` をXcodeで開き、SigningのTeamを自身のDeveloper Accountに設定して、iPhone実機でビルド・実行してください。

「カード待ち受け開始」を押し、iPhoneの上端にNFCカードをかざすと音が鳴ります。

- iOS 17以降
- Xcode 26以降を想定
- 外部ライブラリ不要

## 技術的な話

- Swift / SwiftUI / Core NFC / AVFoundation
- `NFCTagReaderSession` でISO 14443・ISO 18092（FeliCa）・ISO 15693をポーリングし、`didDetect` で音声を再生。
- タグの離脱を確認して `restartPolling()` で待ち受けを再開。
- カードへの書き込みやメモリ内容の読み出しは行いません。重複検知の抑制に用いる識別子はメモリ上のみで扱い、保存・外部送信しません。

### NFCの制約

Core NFCの仕様により、読み取り時にはシステムのシートが表示され、セッションは約60秒で終了します。すべてのNFCカードを検知できるわけではありません。

Suicaでは動作を確認していますが、APA MUSEUMのカードはMIFARE Classic EV1（MF1S50）であり、Core NFCのサポート対象外のため反応しません。ホテルのカードキーについては規格・動作未確認です。

参考：[WWDC19 — Core NFC Enhancements](https://developer.apple.com/videos/play/wwdc2019/715/)

### 音声合成

既定の効果音は、基本周波数や振幅包絡を制御し、フォルマント特性に応じて22個の倍音を加算合成したものです。破裂音、ビブラート、簡易的な残響も加えています。元のCMの録音波形は合成に使用していません。

生成スクリプト `tools/generate_audio.py` はPython・NumPy・SciPyで動作します。元のCM音源は不要です。

```sh
python3 -m pip install numpy scipy
python3 tools/generate_audio.py ApaTouch/apa_synthetic.wav
```

アプリ内で任意の音源（MP3・M4A・WAV等）を取り込むこともできます。既定のWAVを再生できない場合は `AVSpeechSynthesizer` にフォールバックします。取り込む音源の利用に必要な権利は利用者自身で確認してください。

## License

[MIT No Attribution License (MIT-0)](LICENSE.md)

なお、第三者の著作物や商標等に関する権利は、この許諾には含みません。

アパホテルとは関係のない非公式のファンメイドアプリです。公式ロゴや公式の録音音源は同梱していません。

⸻

Even Better!

さらによりよく

— APA MUSEUMにて