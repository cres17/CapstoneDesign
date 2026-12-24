<p align="center">
  <img src="ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png" alt="Daon 앱 아이콘" width="124">
</p>

<h1 align="center">Daon</h1>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-02569B?style=flat&amp;logoColor=white&amp;logo=flutter" alt="Flutter" height="20">
  <img src="https://img.shields.io/badge/WebRTC-333333?style=flat&amp;logoColor=white&amp;logo=webrtc" alt="WebRTC" height="20">
  <img src="https://img.shields.io/badge/Node.js-5FA04E?style=flat&amp;logoColor=white&amp;logo=nodedotjs" alt="Node.js" height="20">
  <img src="https://img.shields.io/badge/Socket.IO-010101?style=flat&amp;logoColor=white&amp;logo=socketdotio" alt="Socket.IO" height="20">
  <br>
  <img src="https://img.shields.io/badge/MySQL-4479A1?style=flat&amp;logoColor=white&amp;logo=mysql" alt="MySQL" height="20">
  <img src="https://img.shields.io/badge/CLOVA%20Speech-03C75A?style=flat&amp;logoColor=white&amp;logo=naver" alt="CLOVA Speech" height="20">
  <img src="https://img.shields.io/badge/OpenAI%20API-412991?style=flat&amp;logoColor=white" alt="OpenAI API" height="20">
  <br>
  <img src="https://img.shields.io/badge/PyTorch-EE4C2C?style=flat&amp;logoColor=white&amp;logo=pytorch" alt="PyTorch" height="20">
  <img src="https://img.shields.io/badge/Hugging%20Face%20Transformers-FFD21E?style=flat&amp;logoColor=black&amp;logo=huggingface" alt="Hugging Face Transformers" height="20">
  <img src="https://img.shields.io/badge/Flask-3BABC3?style=flat&amp;logoColor=white&amp;logo=flask" alt="Flask" height="20">
</p>

얼굴을 가린 채 영상통화부터 하는 소개팅 앱입니다. 통화가 끝나면 방금 나눈 대화를 분석해 호감도 점수와 피드백을 보여 주고, 두 사람이 모두 동의할 때마다 사진, 채팅과 데이트 장소가 차례로 열립니다.

2025년 1월부터 6월까지 둘이 만든 캡스톤디자인입니다. 저는 호감도 예측 모델을 만들고 앱에 연결하는 일을 맡았습니다.

[화면](#화면) · [아키텍처](#아키텍처) · [문제 해결](#문제-해결) · [실행](#실행) · [자세한 설명](docs/how-it-works.md)

## 화면

<p align="center">
  <img src="docs/readme/screens/home.webp" width="100%" alt="왼쪽은 얼굴을 가린 두 사람 사이에 통화 버튼이 있는 홈, 오른쪽은 하트가 62점까지 차 있고 기본 50점에서 12점 오른 호감도 예측">
</p>

<p align="center">
  <img src="docs/readme/screens/steps.webp" width="49%" alt="통화하고, 사진을 열고, 만나기. 상대마다 통화, 사진 공개, 데이트 중 어느 단계인지 보인다">
  <img src="docs/readme/screens/photos.webp" width="49%" alt="서로 동의하면 얼굴이 보임. 두 사람의 사진이 공개된 화면">
</p>
<p align="center">
  <img src="docs/readme/screens/analysis.webp" width="49%" alt="대화에서 좋았던 점과 아쉬운 점. 한 말을 보여 주고 잘 드러난 부분과 아쉬운 부분을 설명한다">
  <img src="docs/readme/screens/past.webp" width="49%" alt="통화마다 달라지는 호감도. 지난 결과 61점과 38점이 목록으로 남는다">
</p>
<p align="center">
  <img src="docs/readme/screens/places.webp" width="49%" alt="두 사람의 중간에서 만날 곳. 가운데에서 400m 떨어진 식당을 사진과 함께 추천한다">
  <img src="docs/readme/screens/chat.webp" width="49%" alt="마음에 든 곳은 채팅으로. 식당 카드를 보내고 여는 시간과 쉬는 날을 확인한다">
</p>

화면에 나오는 사람과 점수, 가게는 모두 예시입니다. 음식 사진은 Wikimedia Commons의 공개 사진입니다([출처](docs/readme/PHOTOS.md)).

## 아키텍처

<p align="center">
  <img src="docs/readme/architecture.png" width="1120" alt="다온 아키텍처. 두 휴대폰의 Flutter 앱이 WebRTC P2P로 영상과 음성을 주고받는다. Node.js 서버는 Socket.IO 시그널링, 동의와 공개 단계, 통화 녹음 받아쓰기, 피드백과 호감도 API를 맡고, MySQL과 CLOVA Speech, OpenAI API, Flask 모델 서버에 연결된다. 번호 1과 2는 호감도 모델, 3은 얼굴 가리기, 4는 공개 단계 판단.">
</p>

영상은 두 휴대폰이 WebRTC로 직접 주고받습니다. 서버는 연결에 필요한 `offer`, `answer`, `ice-candidate`만 중계하고 영상은 받지 않습니다. 통화가 끝나면 앱이 AAC 녹음을 올리고, 받아쓴 대화문을 다시 보내 점수를 받습니다. CLOVA와 OpenAI 키는 서버에만 두었습니다.

<p align="center">
  <img src="docs/readme/flow.png" width="1120" alt="통화 한 번이 점수가 되기까지. ML Kit로 얼굴을 가리고 통화한 뒤 AAC 녹음을 앱 서버로 보낸다. CLOVA Speech가 화자를 나눠 받아 적고, Flask 모델 서버의 KoBigBird가 0에서 1 사이 점수를 계산한다. 휴대폰은 100을 곱한 값을 하트로 보여 준다.">
</p>

| 위치 | 내용 |
|---|---|
| [`lib/`](lib) | Flutter 앱. 통화, 얼굴 마스크, 분석 화면 |
| [`server/server.js`](server/server.js) | 시그널링, 매칭, 동의 단계, 외부 API 중계 |
| [`server/photos.js`](server/photos.js) | 단계를 확인하는 사진 API |
| [`server/model_server.py`](server/model_server.py) | 호감도 추론 서버 |

모델 학습 코드는 비공개 저장소에서 관리합니다.

## 문제 해결

<p align="center">
  <img src="docs/readme/story.png" width="1120" alt="01 왜 생긴 문제인가: 얼굴을 가린 소개팅이라 상대 반응을 읽기 어려움. 02 풀어야 했던 문제: 첫 모델이 모든 대화를 상승으로 예측. 03 어떻게 풀었나: 라벨 전파로 연속 점수를 만듦, 발화 단위 양방향 회귀 모델, 얼굴을 찾기 전까지는 전부 흐리게, 사진 공개는 서버가 판단. 04 결과: 남성 모델 R² 0.587, 여성 모델 R² 0.503, 실사용자 48명 만족도 5점 만점에 4.22점.">
</p>

### 1. 모든 대화를 '상승'으로 예측하던 모델

통화 뒤 인터뷰에서 드러난 호감 변화에 `0`, `0.5`, `1` 라벨을 붙여 학습시켰더니, 어떤 대화를 넣어도 '상승'이 나왔습니다. 조금 오른 대화와 많이 오른 대화가 같은 라벨을 받으니 모델이 둘을 구별할 근거가 없었습니다.

그래서 모델보다 라벨을 먼저 고쳤습니다. 발화를 다시 라벨링하고, 발화마다 KoBigBird의 CLS 벡터를 뽑아 k-NN 그래프로 이었습니다. 여기에 Snorkel의 예측과 세 기준점(`0`, `0.5`, `1`)을 넣고 이웃 발화로 점수를 퍼뜨렸습니다.

```text
F ← (1 − μ) · P · F + μ · Y     (μ = 0.5)

F  발화별 점수     P  이웃 발화로 옮겨 갈 비율     Y  처음 라벨
```

세 값뿐이던 라벨이 0과 1 사이의 연속 점수가 됐고, 문제도 분류에서 회귀로 바꿀 수 있었습니다.

### 2. 어느 발화에서 호감이 움직였는지

대화를 통째로 넣으면 결과는 나와도 언제 분위기가 바뀌었는지는 알 수 없습니다. 대화 속 감정 변화를 다룬 BiERU를 참고해, 앞뒤 문맥을 함께 보며 발화마다 점수를 내는 구조로 만들었습니다.

<p align="center">
  <img src="docs/readme/model.png" width="1120" alt="발화별 호감도 회귀 모델. 라벨 전파로 연속 라벨을 만들고, KoBigBird 벡터에 n-gram CNN을 더해 100차원으로 줄인 뒤, 양방향 GNTB와 LSTM, CNN 특징 추출을 거쳐 회귀 헤드가 발화마다 점수를 낸다.">
</p>

대화 하나를 배치 하나로 넣기 때문에 대화가 길수록 메모리를 많이 씁니다. 혼합 정밀도와 gradient checkpointing으로 사용량을 줄였습니다.

| 모델 | MSE | R² |
|---|---|---|
| 남성 | 0.056 | 0.587 |
| 여성 | 0.045 | 0.503 |

이 값은 학습 실험의 결과입니다. 앱에 붙은 모델은 서빙용으로 따로 학습한 KoBigBird이고 입력도 512토큰에서 잘립니다. 앱에 뜨는 점수가 위 수치만큼 정확하다는 뜻은 아닙니다. 앱을 써 본 48명은 호감도 예측 기능에 5점 만점에 4.22점을 주었습니다.

### 3. 얼굴이 먼저 보이면 안 되는 통화

얼굴을 찾은 다음에 가리면, 찾기 전 몇 프레임 동안 얼굴이 그대로 보입니다. 그래서 순서를 뒤집었습니다. 처음에는 화면을 덮어 두고, 얼굴 위치를 모르면 장면 전체를 흐리게 그립니다.

```dart
/// 얼굴 위치를 모르면 장면 전체를 흐리게 그린다.
bool get isBlurred => faces.isEmpty;
```

상대 영상을 0.5초마다 `RepaintBoundary`로 캡처해 ML Kit로 얼굴을 찾고, 찾은 영역보다 1.2배 넓게 마스크를 씌웁니다. 앞 프레임을 처리하는 중이면 다음 프레임은 건너뛰고, 캡처 파일은 통화가 끝나면 지웁니다. 모두 기기 안에서 일어납니다. 코드는 [`webrtc_face_detection.dart`](lib/services/webrtc_face_detection.dart)와 [`face_mask_overlay.dart`](lib/widgets/face_mask_overlay.dart)에 있습니다.

### 4. 사진 공개를 앱에만 맡기지 않기

앱에서 버튼만 숨기면 사진 주소를 직접 부르는 요청은 막을 수 없습니다. 공개 단계(`1` 통화, `2` 사진, `3` 데이트)를 DB에 두고, 두 사람의 동의가 모두 기록됐을 때만 서버가 단계를 올립니다. 사진 API는 요청을 받을 때마다 단계를 다시 확인합니다.

```js
// 본인이거나, 두 사람 모두 동의해 사진 공개(2단계) 이상인 상대만 볼 수 있다
async function canSee(req, userId) {
  return userId === req.user.id || (await partnerStep(req.user.id, userId)) >= 2;
}
```

누가 동의했는지는 요청 본문이 아니라 JWT의 사용자로만 기록합니다. 남의 이름으로 동의를 보내도 통하지 않습니다.

## 실행

앱 서버, 모델 서버, 앱 순서로 켭니다. 서버에는 MySQL 8이 필요합니다.

```bash
# 1. 앱 서버
cd server && cp .env.example .env && npm ci
mysql -u <사용자> -p <DB 이름> < schema.sql
node server.js

# 2. 모델 서버 (저장소 루트에서, W&B 접근 권한 필요)
pip install flask torch transformers wandb
python server/model_server.py

# 3. 앱
flutter pub get
flutter run --dart-define=SERVER_URL=http://<서버 IP>:5000
```

`.env`에 넣을 값, 이미 쓰던 DB를 올리는 방법, 테스트는 [자세한 설명](docs/how-it-works.md)에 적어 두었습니다.

## 참고한 논문

- Li et al., *BiERU: Bidirectional emotional recurrent unit for conversational sentiment analysis*, Neurocomputing 467, 2022.
- Pukdee et al., *Label propagation with weak supervision*, arXiv:2210.03594, 2022.
- Matsuo et al., *Enhancing Impression Change Prediction in Speed Dating Simulations*, arXiv:2502.04706, 2025.
