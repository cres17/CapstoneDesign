<p align="center">
  <img src="docs/readme/cover.png" width="1120" alt="다온 Daon. 대화가 잘 되고 있는지 점수로 알려 주는 블라인드 소개팅 앱. 기간 2025.01부터 2025.06, 2인 캡스톤디자인, 맡은 역할은 호감도 예측 모델 개발과 앱 연결.">
</p>

얼굴을 가린 채 영상통화부터 하는 소개팅 앱입니다. 통화가 끝나면 방금 나눈 대화가 어땠는지 점수와 피드백으로 알려 줍니다. 서로 동의하면 사진이 열리고, 한 번 더 동의하면 채팅방과 데이트 장소 추천이 열립니다.

캡스톤디자인으로 둘이 만들었습니다. 저는 호감도 예측 모델을 만들어 앱에 연결하는 일을 맡았습니다.

## 무엇을 풀었나

<p align="center">
  <img src="docs/readme/story.png" width="1120" alt="01 왜 생긴 문제인가: 얼굴을 가린 소개팅이라 상대 반응을 읽기 어려움. 02 풀어야 했던 문제: 대화가 잘 되는지 판단할 기준이 없고, 첫 모델은 모든 대화를 상승으로 판단함. 03 어떻게 풀었나: 3단계 평가를 0에서 1 사이 점수로 다시 정의, 시간에 따른 흐름을 봄, 긴 대화를 끝까지 읽는 모델 선택, 앱에 연결해 실제 사용자로 확인. 04 결과: 남성 모델 R² 0.587, 여성 모델 R² 0.503, 실사용자 48명 만족도 5점 만점에 4.22점.">
</p>

### 첫 모델은 모든 대화를 '상승'이라고 했습니다

통화 뒤 인터뷰를 보고 호감 변화를 0, 0.5, 1 세 단계로 나눠 학습시켰습니다. 결과는 어떤 대화를 넣어도 '상승'이었습니다. 세 단계로는 조금 오른 대화와 많이 오른 대화를 구별할 수 없었던 겁니다.

그래서 모델보다 정답을 먼저 고쳤습니다. 발화를 직접 다시 라벨링하고, 비슷한 발화끼리 점수를 나눠 갖게 해서 0과 1 사이를 잇는 점수로 바꿨습니다.

### 호감은 대화 중간에 움직입니다

대화를 통째로 넣으면 어디서 분위기가 바뀌었는지 알 수 없습니다. 대화 속 감정 변화를 다룬 BiERU 논문을 참고해, 앞에서 뒤로 또 뒤에서 앞으로 읽으며 말 한마디마다 점수를 매기게 했습니다. 통화가 길면 뒷부분이 잘리는 문제는 긴 글을 읽는 KoBigBird로 바꿔 해결했습니다.

<p align="center">
  <img src="docs/readme/model.png" width="1120" alt="호감도 모델. 세 단계 평가를 이어진 점수로 다시 만들고, KoBigBird로 지금 말과 앞뒤 말을 함께 읽은 뒤, 두 방향으로 훑고, 긴 흐름을 보는 LSTM과 짧은 변화를 보는 CNN을 합쳐 말마다 점수를 낸다.">
</p>

R²는 남성 모델 0.587, 여성 모델 0.503이 나왔습니다. 다만 이 수치는 학습 실험의 결과입니다. 앱에 붙은 모델은 서빙용으로 따로 만든 것이라, 앱에 뜨는 점수가 그만큼 정확하다는 뜻은 아닙니다. 앱은 48명이 직접 써 봤고, 호감도 예측 기능에 5점 만점에 4.22점을 받았습니다.

## 화면

통화부터 시작합니다. 통화내역에서 상대마다 어디까지 왔는지 보이고, 둘 다 동의하면 얼굴이 공개됩니다.

<p align="center">
  <img src="docs/readme/screens/home.webp" width="24%" alt="홈. 얼굴을 가린 두 사람 사이에 통화 버튼이 있다">
  <img src="docs/readme/screens/history.webp" width="24%" alt="통화내역. 상대마다 통화, 사진 공개, 데이트 중 어느 단계인지 보인다">
  <img src="docs/readme/screens/photos.webp" width="24%" alt="서로 동의해 사진이 공개된 화면">
  <img src="docs/readme/screens/chat.webp" width="24%" alt="채팅. 추천받은 식당을 카드로 공유했다">
</p>

대화가 어땠는지는 여기서 확인합니다. 만나기로 했다면 두 사람의 가운데쯤에서 갈 만한 곳을 찾아 줍니다.

<p align="center">
  <img src="docs/readme/screens/prediction.webp" width="24%" alt="호감도 예측. 하트가 62점까지 차 있고 기본 50점에서 12점 올랐다">
  <img src="docs/readme/screens/analysis.webp" width="24%" alt="대화 분석. 잘 드러난 부분과 아쉬운 부분을 나눠 보여 준다">
  <img src="docs/readme/screens/places.webp" width="24%" alt="데이트 장소. 만날 상대를 고르고 중간 지점을 찾는다">
</p>

화면에 나오는 사람과 점수, 가게는 모두 예시입니다.

## 어떻게 이어져 있나

<p align="center">
  <img src="docs/readme/flow.png" width="1120" alt="통화 한 번이 점수가 되기까지. 휴대폰에서 얼굴을 가리고 통화한 뒤 녹음을 앱 서버로 보낸다. 앱 서버는 클로바 스피치로 대화를 글로 바꾸고, Python 모델 서버가 0에서 1 사이 점수를 계산한다. 휴대폰은 결과를 하트로 보여 준다.">
</p>

영상은 두 휴대폰이 직접 주고받습니다. 서버는 상대를 이어 주고, 통화가 끝난 뒤 녹음을 받아 글로 바꿉니다. 사진 공개 여부는 화면이 아니라 서버가 확인하기 때문에, 동의하지 않은 상대의 사진은 받아 볼 수 없습니다.

앱은 [`lib/`](lib), 앱 서버와 모델 서버는 [`server/`](server)에 있습니다. 학습 코드는 비공개 저장소에서 관리합니다.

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
