# ApaTouch
非公式のファンメイド NFC 効果音プレイヤー。iOS 17+、外部依存なし。

## 制作のきっかけ / Inspired by APA MUSEUM

アパホテルの理念と、それを伝えるアパミュージアムの展示の完成度に感銘を受けたことが、本プロジェクトのきっかけです。特に、カードをかざすと音が鳴る体験が印象に残り、その楽しさを手元の iPhone でも味わえるよう制作しました。

このアプリは、実際のミュージアムでの体験に代わるものではありません。ぜひ現地でも、アパホテルの歴史や工夫、体験型展示をお楽しみください。

**[APA MUSEUM 公式サイト](https://www.apahotel.com/museum/makuhari/)**（アパホテル＆リゾート〈東京ベイ幕張〉）

本プロジェクトはアパホテル株式会社およびアパグループとは関係のない、非公式の個人制作アプリです。公式の承認・協賛を受けたものではなく、公式ロゴ・CMの録音音源は同梱していません。

## 実機起動
1. ApaTouch.xcodeproj を Xcode で開く。
2. ApaTouch ターゲットの Signing & Capabilities で自分の Team と一意な Bundle Identifier を設定。Near Field Communication Tag Reading が利用できるプロビジョニングを用意する。
3. NFC 対応 iPhone を選択して Run。
4. 音を試す → カード待ち受け開始 → iPhone の上端にカードを1枚ずつかざす。
5. カードを離して再タッチ。同一セッションで繰り返し検知する。iOS のシートをキャンセルするか、時間切れになると待ち受け終了。再度開始ボタンを押す。

## 音源
初期状態は独自のフォルマント合成による短い WAV を再生する（公式音源ではない）。WAV が再生できない場合は AVSpeechSynthesizer による「アパァー！」へフォールバックする。ファイル選択で自分で用意した MP3/M4A/WAV 等を取り込むと、以後 AVAudioPlayer で再生する。音源はアプリ内にコピーし、再起動後も使える。公式の録音音源は同梱していない。取り込む音源の利用・再配布に必要な権利は利用者自身で確認すること。消音スイッチに関係なくメディア音量で再生する。

## NFC
- NFCTagReaderSession: ISO 14443 / ISO 18092 / ISO 15693。
- FeliCa system codes は 0003 (Suica等)、FE00 (Edy等)、88B4 (Lite-S)、12FC (NFC Forum Type 3) と一部地域交通IC。
- ISO 7816 AID は NFC Forum NDEF application (D2760000850101)。すべての ISO 7816 タグが検知できるわけではない。
- 検知イベントで音を再生し、接続後に isAvailable を確認してタグ離脱後 restartPolling。接続エラー時は再ポーリングし、同じ識別子の短時間の連打を抑制する。接続エラー時の素早い再タッチは抑制される場合がある。
- カード内容の読み取りや書き込みは行わない。連打抑制用の識別子はメモリのみで保持し、カード番号や ID を画面・ファイル・ネットワークへ出力しない。
- Core NFC の制限により、システムの読み取りシート、約60秒のセッション制限、カード規格の制約がある。MIFARE Classic 等や決済カードは非対応の場合あり。APA MUSEUM CARD およびホテルのカードキーの規格と動作は未確認。

## 検証状況
Linux 上で Swift ソースの構文解析、plist / pbxproj 構文および ZIP の整合性を確認。Xcode / iOS SDK での型チェック、署名・ビルド、実機 NFC、音声再生の検証は未実施。

## 参考
- https://developer.apple.com/documentation/corenfc/nfctagreadersession
- https://developer.apple.com/documentation/corenfc/nfctag-swift.enum/isavailable
- https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.nfc.readersession.felica.systemcodes


## 合成音声 v2
既定音源は独自のフォルマント合成による短いWAVです。500Hz付近から465Hz付近への下降、子音の短い破裂、減衰を再現する試作です。CM音源そのものは同梱していません。既存のカスタム音源がある場合は優先され、「合成音声に戻す」で新しい既定音源を選べます。WAVが再生できない場合のみTTSにフォールバックします。
