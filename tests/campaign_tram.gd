extends "res://tests/campaign_continuity.gd"
## 같은 사건·복원을 전차로 이동하면서 푼다. 노선도 해금 뒤에는 M과 노선 선택 키만 쓴다.
func play() -> void:
    rail=true
    await super.play()
