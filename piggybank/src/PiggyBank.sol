// SPDX-License-Identifier: MIT
// ^ 라이선스 식별자. 컴파일러가 강제하진 않지만 없으면 경고. MIT는 가장 흔한 오픈소스 라이선스.

pragma solidity ^0.8.20;
// ^ 컴파일러 버전 지정. ^0.8.20 = 0.8.20 이상 0.9.0 미만 허용 (semver caret).
//   0.8.x 부터 산술 overflow/underflow 자동 revert (이전엔 wrap-around 버그 자주 발생).

/// @title PiggyBank - 학습용 ETH 저금통
/// @notice owner만 출금 가능, 누구나 입금 가능
//  ^ NatSpec 주석 (/// 또는 /** */). 컴파일러가 ABI에 메타데이터로 포함, Etherscan/지갑 UI에 노출됨.

contract PiggyBank {
    // contract = 클래스 비슷. 배포되면 고유한 주소(20바이트)를 가진 인스턴스가 됨.
    // 모든 storage 변수는 영구 저장 (블록체인에 기록, 수정 시 가스비 발생).

    address public immutable owner;
    // address      : 20바이트 이더리움 주소 타입
    // public       : 자동으로 getter 함수 owner() 생성 → 외부에서 읽기 가능
    // immutable    : 생성자에서 1번만 할당. storage 안 쓰고 바이트코드에 박혀서 가스 매우 저렴.
    //                (constant는 컴파일 타임 상수, immutable은 배포 타임 상수)

    // ─── Events ───────────────────────────────────────────────
    // 이벤트는 트랜잭션 로그에 기록됨. 컨트랙트는 못 읽고, 외부(프론트, 인덱서)에서 구독.
    // 가스 저장보다 훨씬 쌈. "DB INSERT" 대신 "로그 출력" 느낌.
    event Deposited(address indexed from, uint256 amount);
    event Withdrawn(address indexed to, uint256 amount);
    // indexed : 최대 3개까지 가능. 로그의 topic으로 들어가 필터링/검색 가능.
    //           indexed 아닌 값은 data 영역에 들어감 (검색 불가, 저장만).

    // ─── Custom Errors ────────────────────────────────────────
    // require("문자열")보다 가스 ~50% 절약. 0.8.4+ 부터 사용 가능.
    // 컴파일되면 4바이트 셀렉터(keccak256(시그니처)[:4])로 던져짐.
    error NotOwner();
    error ZeroDeposit();
    error InsufficientBalance();
    error TransferFailed();

    // ─── Modifier ─────────────────────────────────────────────
    // 함수 데코레이터. _ 위치에 원래 함수 본문이 끼워넣어짐.
    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        //  msg.sender : 이 함수를 호출한 주소 (EOA 또는 다른 컨트랙트)
        //  revert     : 트랜잭션 전체 롤백 + 가스 환불 (사용 안 된 부분만)
        _;
        // _ = 원래 함수 본문이 여기로 치환됨
    }

    // ─── Constructor ──────────────────────────────────────────
    // 배포 시 단 1번만 실행. 이후엔 호출 불가.
    constructor() {
        owner = msg.sender;
        // 배포 트랜잭션을 보낸 EOA가 owner가 됨.
    }

    // ─── 입금 ────────────────────────────────────────────────
    // external : 외부에서만 호출 가능 (내부에서 deposit() 못 부름). public보다 가스 약간 저렴.
    // payable  : ETH 받을 수 있는 함수 표시. 없으면 ETH 같이 보낼 때 revert.
    function deposit() external payable {
        if (msg.value == 0) revert ZeroDeposit();
        //  msg.value : 이 호출과 함께 전송된 ETH 양 (wei 단위, 1 ETH = 1e18 wei)
        emit Deposited(msg.sender, msg.value);
        //  emit : 이벤트 발행. 로그에 기록되어 프론트가 구독 가능.
        // ※ ETH는 payable 함수가 호출되는 순간 자동으로 컨트랙트 balance에 더해짐.
        //    별도로 "balance += msg.value" 같은 코드 안 써도 됨.
    }

    // ─── 출금 ────────────────────────────────────────────────
    function withdraw(uint256 amount) external onlyOwner {
        // uint256 : 부호없는 256비트 정수. Solidity의 기본 정수 타입.
        // onlyOwner 모디파이어가 먼저 실행됨 → 권한 체크 통과해야 본문 실행.

        if (amount > address(this).balance) revert InsufficientBalance();
        //  address(this)         : 이 컨트랙트 자신의 주소
        //  address(this).balance : 컨트랙트가 보유한 ETH 잔액 (wei)

        (bool ok, ) = owner.call{value: amount}("");
        //  .call{value: x}("")  : ETH 전송의 권장 방식 (2024+ 표준)
        //  - 과거 .transfer() / .send()는 가스 2300 하드코딩 → 스마트월렛 호환성 깨짐
        //  - .call은 모든 가스 forward, 받는 쪽 fallback도 정상 실행 가능
        //  - 반환: (성공여부, 반환데이터). 여기선 데이터 안 쓰니 빈자리(,).
        //  ※ 보안: .call은 reentrancy 위험 있음. 학습용이라 생략했지만 실무에선
        //    "Checks-Effects-Interactions" 패턴 + ReentrancyGuard 사용.

        if (!ok) revert TransferFailed();
        emit Withdrawn(owner, amount);
    }

    // ─── 잔액 조회 ────────────────────────────────────────────
    // view     : storage 읽기만 함. 트랜잭션 불필요, 가스 0 (eth_call로 조회).
    // pure     : storage 안 읽고 안 씀. 순수 함수.
    // returns  : 반환 타입 명시.
    function balance() external view returns (uint256) {
        return address(this).balance;
    }

    // ─── receive ─────────────────────────────────────────────
    // 특수 함수. 컨트랙트로 plain ETH 전송(calldata 없이)이 들어오면 자동 호출됨.
    // 예: 메타마스크에서 그냥 "Send ETH"로 컨트랙트 주소에 송금하면 여기로 옴.
    // - 시그니처 고정: external payable, 인자/반환 없음.
    // - 없으면 plain transfer를 받지 못하고 revert.
    // (calldata가 있는데 매칭되는 함수가 없으면 fallback() 함수가 호출됨, 그건 별개)
    receive() external payable {
        if (msg.value == 0) revert ZeroDeposit();
        emit Deposited(msg.sender, msg.value);
    }
}

/*
 ─── 핵심 키워드 요약 ─────────────────────────────────────
 가시성 (visibility):
   public   - 어디서든 호출 가능, 자동 getter 생성
   external - 외부에서만 호출 (가스 약간 저렴)
   internal - 자기 + 상속받은 컨트랙트만
   private  - 자기 자신만

 상태변경자 (state mutability):
   (없음)  - storage 변경 가능
   view    - storage 읽기만 (트랜잭션 불필요)
   pure    - storage 안 건드림
   payable - ETH 받을 수 있음

 글로벌 변수:
   msg.sender - 호출자 주소
   msg.value  - 함께 전송된 ETH (wei)
   msg.data   - 호출 calldata 전체
   block.timestamp - 블록 생성 시각 (unix epoch)
   block.number    - 블록 번호
   tx.origin  - 트랜잭션 최초 발신자 (보안상 거의 안 씀)

 단위:
   1 ether = 1e18 wei
   1 gwei  = 1e9  wei  (가스 가격 표현에 주로 사용)

 데이터 위치 (string/array/struct에 필요):
   storage  - 영구 저장 (블록체인)
   memory   - 함수 실행 중에만, 휘발성
   calldata - 함수 인자, 읽기 전용, memory보다 저렴
*/
