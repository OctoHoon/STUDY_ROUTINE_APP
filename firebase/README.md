# 친구 서버(Firebase) 규칙

앱의 친구 기능이 쓸 Firestore 보안 규칙과 그 시험입니다. 아직 진짜 프로젝트에는 연결하지 않았습니다.
연결되면 `lib/data/friend_service.dart`의 `FriendService` 약속대로 `FirestoreFriendService`를 만들고
`lib/data/friend_sync.dart`의 `friendService`를 바꿉니다. 화면은 그대로 씁니다.

| 자리 | 내용 | 읽을 수 있는 사람 |
| --- | --- | --- |
| `cards/{uid}` | 집 카드(`HouseCard.toJson`을 글로), 올린 시각 | 나, 서로 친구 |
| `faces/{uid}` | 펫 이름·종·단계 | 나, 요청을 주고받은 사이 |
| `codes/{코드}` | 코드의 주인 | 코드를 아는 사람(목록은 못 봄) |
| `links/{쌍}` | 요청·친구 관계 | 두 사람 |
| `blocks/{uid}/who/{상대}` | 차단 | 나 |
| `reports/{id}` | 신고 | 관리자(Firebase 콘솔) |

시험: Node 22와 Java 25가 있는 컴퓨터에서 `cd firebase && npm install && npm test`. PR을 올리면 GitHub에서도 돕니다.
