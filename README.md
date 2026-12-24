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

영상통화로 먼저 대화하고, 서로 동의하면 사진 공개와 데이트로 이어지는 소개팅 앱입니다. 통화가 끝나면 대화 내용에 대한 피드백과 호감도 예측 결과를 확인할 수 있습니다. Flutter로 앱을 만들고, Node.js 서버와 별도의 Python 모델 서버를 연결했습니다.

[화면](#화면) · [구조](#구조) · [영상통화](#영상통화) · [대화 분석](#대화-분석) · [호감도 모델](#호감도-모델) · [실행](#실행) · [테스트](#테스트)

## 화면

처음에는 상대의 얼굴을 가린 채 통화하고, 두 사람이 동의할 때마다 사진, 채팅, 데이트 장소가 차례로 열립니다.

<div align="center">

| 화면 | 할 수 있는 일 |
|:---:|:---|
| 홈 | 통화 상대 찾기, 대화 분석과 호감도 예측 결과로 이동 |
| 영상통화 | 얼굴을 가린 상대와 통화. 마이크 끄기, 카메라 전환, 통화 종료 |
| 통화내역 | 상대마다 지금 어느 단계인지 보고 사진 공개와 데이트에 동의 |
| 단계 알림 | 서로 동의한 순간 상대의 사진 또는 새로 열린 채팅방을 확인 |
| 대화 분석 · 호감도 예측 | 통화별 피드백과 호감 지수 확인 |
| 데이트 장소 | 함께 갈 상대를 고르고, 종류·이름·거리로 찾아 상세 정보를 본 뒤 채팅에 공유 |
| 채팅 | 데이트에 동의한 상대와 대화하고 공유한 장소를 카드로 확인 |
| 설정 | 프로필 사진(최대 6장), 닉네임과 관심사, 위치, 비밀번호 변경, 로그아웃과 회원 탈퇴 |

</div>

화면 그림은 [`app-test` 워크플로](https://github.com/cres17/CapstoneDesign/actions/workflows/app-test.yml)의 실행 결과에 `daon-screenshots`로 첨부됩니다. 로그인 이후의 화면을 직접 써 보려면 Node 서버와 MySQL이 필요합니다.

## 구조

<p align="center">
  <img src="docs/assets/readme/architecture.svg" alt="다온 시스템 구성" width="1120">
</p>

앱의 회원 정보와 관계 상태는 Express가 관리하고 MySQL에 저장합니다. Socket.IO는 통화 연결에 필요한 신호와 채팅 메시지를 전달합니다. 영상과 음성은 WebRTC로 두 기기가 직접 주고받습니다.

통화가 끝나면 앱이 녹음 파일을 Node 서버로 보내고, 서버가 CLOVA Speech로 대화문을 얻습니다. 이 대화문을 OpenAI와 Flask 모델 서버에 각각 보내 대화 피드백과 호감 점수를 받습니다. 외부 서비스의 키는 Node 서버에만 둡니다.

<div align="center">

| 코드 | 담당 기능 |
|:---:|:---:|
| `lib/screens/` | 통화, 분석 결과, 채팅, 데이트 장소, 설정 화면 |
| `lib/services/` | 인증, 시그널링, 얼굴 감지, 분석 결과 저장 |
| `lib/widgets/` | 로고, 하트, 사진 넘기기, 장소 카드처럼 여러 화면이 함께 쓰는 요소 |
| `server/server.js` | REST API, Socket.IO, 외부 API 중계 |
| `server/photos.js` · `server/places.js` | 프로필 사진 여러 장의 저장과 공개 범위, 데이트 장소 조회와 채팅 공유 |
| `server/schema.sql` · `server/migrations/` | 회원, 프로필 사진, 관계 단계, 채팅방과 메시지 테이블. 쓰고 있던 DB에 적용할 변경 |
| `server/model_server.py` | 호감도 모델 로드와 추론 |

</div>

## 영상통화

매칭 요청이 들어오면 매칭을 기다리는 접속자 중에서 상대를 고르고, 두 사람에게 서로를 돌려줍니다. 상대가 없을 때는 대기 목록에 등록합니다. 발신 앱의 offer, 수신 앱의 answer, 양쪽의 ICE candidate를 Socket.IO로 교환한 뒤 WebRTC 연결을 시작합니다.

통화 중 상대 얼굴에는 마스크 이미지를 덮습니다. 상대 영상의 프레임을 `RepaintBoundary`로 0.5초마다 캡처하고, ML Kit가 찾은 얼굴 위치에 오버레이를 그립니다. 얼굴 감지와 마스크 합성은 기기에서 처리합니다. 첫 얼굴을 확인하기 전에는 영상을 덮어 두고, 얼굴을 찾지 못한 장면은 흐리게 보여 줍니다.

통화가 끝나면 양쪽 앱이 각각 종료 이벤트와 저장 요청을 보내므로, 서버는 수락된 통화마다 한 번만 기록합니다.

## 관계 단계와 채팅

**통화 → 사진 공개 → 데이트** 순서로 진행됩니다. 다음 단계로 넘어가려면 두 사람의 동의가 모두 필요합니다. 한 명이 거절하면 상대 목록에서 삭제됩니다.

사진은 사진 공개 단계부터 조회할 수 있습니다. 데이트 단계에 도달하면 채팅방을 만들고, 해당 방에 참여한 사용자만 메시지를 보내거나 받을 수 있도록 서버에서 확인합니다. 메시지는 `chat_messages`에 저장합니다.

데이트 장소는 두 사람의 위치 중간 지점을 기준으로 찾습니다. 데이트에 서로 동의한 상대가 여럿이면 누구와 만날지 먼저 고르고, 장소 목록과 상세 화면에 그 상대의 이름이 계속 보입니다. 앱이 계산한 좌표를 `/api/date-spots`로 보내면 서버가 TourAPI에서 반경 5km의 장소를 조회합니다. 맛집, 카페, 볼거리, 전시·문화 중에서 고르고 이름, 음식 종류, 거리로 좁힙니다. 장소를 누르면 사진과 영업시간을 보고 상대와의 채팅에 공유할 수 있습니다. 공유할 때 앱은 장소 번호만 보내고 제목과 사진은 서버가 TourAPI에서 읽어 채웁니다.

## 대화 분석

<p align="center">
  <img src="docs/assets/readme/workflow.svg" alt="통화 후 분석 과정" width="1120">
</p>

AAC 녹음을 한국어 대화문으로 변환한 뒤, 다음 두 결과를 따로 요청합니다.

- **대화 피드백** — 주제 탐색, 자아 노출, 경청과 협력적 반응을 화자별로 분석합니다. 각 항목의 대표 발화, 잘 드러난 부분, 아쉬운 부분을 JSON으로 받습니다. 대표 발화는 대화문에 실제로 있는 문장일 때만 화면에 표시합니다.
- **호감도 예측** — 대화문과 성별을 모델 서버에 전달해 점수를 얻습니다. 앱에서는 점수에 100을 곱해 호감 지수로 표시합니다.

대화 피드백은 앱 문서 디렉터리의 `analysis_results_<사용자 id>.json`에, 호감도 기록은 SharedPreferences에 계정마다 따로 저장합니다. 로그아웃해도 남지만 다른 계정에서는 보이지 않고, 회원 탈퇴하면 지웁니다. 분석 결과를 서버 DB에 쌓는 구조는 아닙니다.

## 호감도 모델

<p align="center">
  <img src="docs/assets/readme/model-architecture.svg" alt="호감도 모델의 학습 및 서빙 구성" width="1120">
</p>

대화 후 인터뷰에서 드러난 호감 변화에 `0 / 0.5 / 1` 라벨을 부여했습니다. 회귀 실험에서는 이산 라벨만으로 변화의 강도를 표현하기 어려워 발화 임베딩의 유사도와 약한 지도 신호를 이용해 연속 라벨을 만들었습니다.

### 라벨과 회귀 학습

KoBigBird의 CLS 벡터로 발화를 표현하고, Snorkel의 예측과 k-NN 그래프를 이용해 라벨을 전파합니다. 그래프에는 라벨러별 dongle 노드와 `0 / 0.5 / 1` anchor를 둡니다. 전파식은 `F ← (1−μ)PF + μY`이며, 기본 μ는 0.5입니다.

회귀 모델은 아래 순서로 발화별 점수를 계산합니다.

<div align="center">

| 모듈 | 처리 |
|:---:|:---:|
| `TransformerEmbed` | 현재 발화와 좌우 문맥을 KoBigBird로 인코딩하고, 3·4·5-gram CNN 표현을 더해 100차원으로 투영 |
| 양방향 `GNTB` | 앞에서 뒤로, 뒤에서 앞으로 대화를 읽으며 발화 간 영향을 누적 |
| `TFEModule` | 순·역방향 상태를 LSTMCell과 CNN에 통과시켜 연속 흐름과 지역 패턴을 결합 |
| 회귀 헤드 | TFE 출력과 좌우 발화 표현을 이어 발화별 연속 점수를 출력 |

</div>

대화 하나를 배치 하나로 학습합니다. Adam의 학습률은 `1e-5`, 손실은 MSE이며 좌우 문맥이 모두 있는 발화만 손실에 반영합니다. 학습·검증 비율은 80:20이고, 혼합 정밀도와 gradient checkpointing으로 메모리 사용을 줄였습니다.

### 분류 실험과 앱 서빙

호감 상승 여부를 구분하는 모델도 별도로 학습했습니다. 현재 발화와 대화 기록을 최대 4096토큰으로 넣고, KoBigBird의 CLS와 max-pooling 결과를 연결해 이진 분류합니다. 라벨이 0.5를 넘으면 상승으로 처리하며, `BCEWithLogitsLoss`와 AdamW를 사용합니다.

앱의 Flask 서버는 시작할 때 W&B에서 남성·여성 모델 아티팩트를 받아 `AutoModelForSequenceClassification`으로 로드합니다. 이 서빙용 아티팩트를 생성한 학습 코드는 학습 저장소에 포함되어 있지 않습니다. 위 회귀·분류 노트북의 출력과 서빙 아티팩트를 같은 모델로 보아서는 안 됩니다.

### 기록된 결과

<div align="center">

| 관점 | 분류 정확도 | 분류 F1 | 회귀 MSE | 회귀 R² |
|:---:|:---:|:---:|:---:|:---:|
| 남성 | 0.607 | 0.756 | 0.056 | 0.587 |
| 여성 | 0.536 | 0.606 | 0.045 | 0.503 |

</div>

실사용자 48명의 호감도 예측 기능 만족도는 5점 만점에 4.22점이었습니다. 분류와 회귀의 수치는 서로 다른 실험 결과입니다. 학습 코드는 비공개 저장소 `likeability_expectation`에서 관리합니다.

## 기술별 역할

<p align="center">
  <img src="docs/assets/readme/components.svg" alt="기술 구성과 담당 기능" width="1120">
</p>

### 앱과 기기 기능

Flutter가 로그인부터 통화·분석·채팅·설정까지 화면을 구성합니다. HTTP 요청과 Socket.IO 연결은 서로 역할이 다릅니다. 회원 정보와 분석 요청은 HTTP로 보내고, 매칭 신호와 채팅 메시지는 지속 연결로 전달합니다.

<div align="center">

| 기술 | 이 앱에서 하는 일 |
|:---:|:---:|
| Flutter · Dart | 화면, 내비게이션, 통화 상태와 분석 결과 표시 |
| flutter_webrtc | 카메라·마이크 스트림과 상대 스트림을 연결하는 WebRTC 클라이언트 |
| socket_io_client · Socket.IO | 매칭, offer·answer·ICE 교환, 채팅방 참가와 실시간 메시지 전달 |
| Google ML Kit · image | 영상 프레임에서 얼굴 위치를 찾아 마스크를 합성하는 기기 내 처리 |
| flutter_sound | 통화 후 분석에 넘길 녹음 처리 |
| Geolocator · TourAPI | 두 사람의 위치를 바탕으로 중간 지점 주변 데이트 장소 조회 |
| image_picker · cached_network_image | 프로필 사진 선택과 네트워크 이미지 표시 |
| SharedPreferences · path_provider | 앱 설정과 로컬 파일을 다루는 저장 수단 |
| permission_handler | 카메라·마이크·위치 등 기기 기능 사용 권한 요청 |

</div>

### API와 저장소

Express는 인증, 회원 정보, 관계 단계, 채팅 기록과 외부 분석 서비스의 요청 창구입니다. MySQL에는 회원과 관계 상태를 저장합니다. 사진 공개와 채팅방 생성은 화면에서만 제어하지 않고 서버가 현재 관계 단계를 확인합니다.

<div align="center">

| 기술 | 요청 처리 |
|:---:|:---:|
| Node.js · Express | REST API와 외부 API 중계. 서버 진입점은 `server/server.js` |
| bcryptjs · jsonwebtoken | 비밀번호 해시와 로그인 JWT 발급·검증 |
| mysql2 · MySQL | 회원, 통화 상대, 관계 단계, 채팅방과 메시지 영속화 |
| multer | 프로필 사진과 녹음 파일 업로드 수신 |
| CLOVA Speech | 업로드한 녹음에서 분석에 사용할 대화문 생성 |
| OpenAI API | 대화문을 바탕으로 대화 피드백 생성 |
| Flask | Node 서버의 예측 요청을 받는 별도 모델 서버 |
| PyTorch · Transformers | 관점에 맞는 KoBigBird 모델을 로드하고 sigmoid 점수 계산 |
| Weights & Biases | 서빙 모델 아티팩트 배포. `MODEL_ARTIFACT_VERSION`으로 특정 버전을 고정할 수 있음 |

</div>

모델 서버의 `POST /analyze`는 `input_text`와 `gender`를 검사하고, 최대 512토큰으로 추론합니다. 학습 노트북의 긴 문맥 분류 실험과 이 서빙 경로는 입력 길이와 저장 형식이 다릅니다. 앱은 반환 점수에 100을 곱해 호감 지수로 보여 줍니다.

구현은 [앱 코드](lib), [API 서버](server/server.js), [DB 스키마](server/schema.sql), [모델 서버](server/model_server.py)에서 확인할 수 있습니다.

## 실행

### 1. Node 서버

```bash
git clone https://github.com/cres17/CapstoneDesign.git
cd CapstoneDesign/server
cp .env.example .env
npm ci
```

`.env`에 MySQL 접속 정보와 `JWT_SECRET`, `OPENAI_API_KEY`, `CLOVA_SPEECH_SECRET`, `CLOVA_SPEECH_URL`, `TOUR_API_KEY`를 입력합니다. `server/schema.sql`로 테이블을 준비한 뒤 실행합니다. 이미 쓰고 있는 DB에는 새 서버를 켜기 전에 아래 파일을 번호 순서로 적용합니다. 적용하지 않으면 서버가 필요한 파일을 알려 주고 시작하지 않습니다.

```bash
mysql -u <사용자> -p <DB 이름> < migrations/001-profile-photos.sql
mysql -u <사용자> -p <DB 이름> < migrations/002-chat-places.sql
```

준비가 끝나면 서버를 실행합니다.

```bash
node server.js
```

`JWT_SECRET`은 32자 이상이어야 합니다. 가입과 로그인 외의 API 요청 및 Socket.IO 연결에서는 JWT로 사용자를 확인합니다.

### 2. 모델 서버

저장소 루트에서 실행합니다. W&B 인증과 모델 아티팩트 접근 권한이 필요합니다.

```bash
pip install flask torch transformers wandb
python server/model_server.py
```

기본 주소는 `127.0.0.1:5001`입니다. Node 서버가 `/api/predict` 요청을 중계하며, `MODEL_ARTIFACT_VERSION`으로 사용할 가중치 버전을 고정할 수 있습니다.

### 3. 앱

```bash
flutter pub get
flutter run --dart-define=SERVER_URL=http://<서버-IP>:5000
```

앱에는 서버 주소만 전달합니다. 배포할 때는 HTTPS 주소를 사용합니다.

## 테스트

```bash
# 앱: 저장소 루트에서
flutter analyze --no-fatal-infos
flutter test

# 서버: MySQL 8이 필요합니다
cd server && npm test
```

앱 테스트는 화면 동작, 인증과 요청 형식, 매칭과 분석 작업의 순서를 확인합니다. 서버 테스트는 실제 MySQL에 스키마를 적용하고 서버를 따로 띄워 인증, 사진 공개 범위, 통화 기록, 장소 공유를 확인합니다. 서버 테스트는 시작할 때 테이블을 지우고 다시 만들므로 운영 DB를 가리키지 않게 합니다. 자세한 범위는 [server/TESTING.md](server/TESTING.md)에 있습니다.

`lib`, `test`, `assets`나 `server`를 바꾼 PR에서는 GitHub Actions가 같은 검사를 실행합니다. 앱은 디버그 APK까지 만듭니다. 두 기기 사이의 실제 영상 연결과 외부 API의 응답은 자동으로 검사하지 않습니다.

## 참고

- Li et al., *BiERU: Bidirectional emotional recurrent unit for conversational sentiment analysis*, Neurocomputing 467, 2022.
- Pukdee et al., *Label propagation with weak supervision*, arXiv:2210.03594, 2022.
- Matsuo et al., *Enhancing Impression Change Prediction in Speed Dating Simulations*, arXiv:2502.04706, 2025.
