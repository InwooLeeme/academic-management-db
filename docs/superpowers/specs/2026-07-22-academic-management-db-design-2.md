# 학사 관리 시스템 DB 설계 (Spec v2)

작성일: 2026-07-22
대상 과제: PostgreSQL 종합 실습 — 학사 관리 시스템 ERD 설계 및 DDL/DML 실습
기준 문서: `docs/design-prompt.md` (컨설팅 요청서 형식 설계 프롬프트)

> v2 개정 사유: v1은 design-prompt.md가 필수로 요구한 "신입생 집계 조회"와 "졸업요건(이수학점) 충족 판별 조회"가 누락되어 있었고, 반대로 design-prompt.md상 "(선택)" 항목이던 "정원 대비 여석"·"GPA"를 필수처럼 다루고 있었다. v2는 design-prompt.md를 처음부터 다시 검토해 요구사항·쿼리 세트의 필수/선택 구분을 바로잡았다.

설계 순서: **문제 상황 정의 → 요구사항 정의 → 개념적 설계(ERD) → 논리적/물리적 설계(테이블·DDL)**

## 1. 목표 및 성공 기준

PostgreSQL 위에 학사 관리 시스템을 설계·구축하고, 과제 채점표가 요구하는 산출물 2종을 완성한다.

**성공 기준 (채점표 기준):**
- [ ] ERD 완성 — 범례 포함, 관계선 겹침 없음 (제출물 1)
- [ ] 리포트 PDF 완성 — 요구사항 정의서 + 접속 결과 화면 + 문항별 실습 결과(SQL + 결과 화면) (제출물 2)
- [ ] `CREATE DATABASE` / `CREATE SCHEMA` 실행 및 접속 확인
- [ ] 제약 조건 포함 DDL 로 5개 테이블 생성
- [ ] 각 테이블 최소 10건 이상 샘플 데이터
- [ ] 실습 항목별 쿼리: WHERE + ORDER BY / COALESCE / CASE WHEN / 날짜 함수 / 교차 테이블 JOIN / 신입생 집계 / 졸업요건 판별
- [ ] 문항마다 SQL 블록과 실행 결과 스크린샷이 1:1로 존재 (누락 감점 방지)

## 2. 문제 상황 정의 (Problem Definition)

**배경**: 한빛대학교 학사지원팀은 학과·교수·학생·과목·수강신청 정보를 엑셀 파일과 개별 부서 문서로 흩어 관리해왔다. 그 결과 다음 문제가 반복적으로 발생한다.

- 학생 한 명이 어느 학과 소속이고 어떤 과목을 듣는지 여러 파일을 대조해야만 확인 가능
- 동일 과목에 같은 학생이 중복으로 수강신청되어도 걸러지지 않음
- 재학/휴학/졸업 상태가 부서마다 다르게 기록되어 통계를 낼 수 없음
- 과목과 담당 교수의 매핑이 파일마다 달라 담당자 확인에 시간이 걸림
- 강의실 정원을 초과해 수강신청을 받는 사고가 최근 발생
- 매 학기 신입생이 몇 명 입학했고 어느 학과로 배정되었는지 즉시 집계가 안 되어 신입생 오리엔테이션 준비가 매번 늦어짐
- 졸업 요건(이수 학점 등)을 충족한 학생을 자동으로 걸러낼 수 없어, 졸업 사정 때마다 전체 학생 성적을 수작업으로 재계산

**해결 목표**: 이 정보를 관계형 DB로 통합해 데이터 무결성(중복·잘못된 값 방지)을 보장하고, 위 7가지 문제 각각에 대응하는 조회·통계를 SQL로 즉시 얻을 수 있게 한다.

## 3. 요구사항 정의 (Requirements)

문제로부터 시스템이 반드시 해야 할 것을 기능/데이터/제약으로 분해한다. 각 항목은 이후 설계(ERD·DDL·쿼리)의 근거이며, 설계 요소마다 아래 번호로 추적 가능해야 한다.

### 3.1 기능 요구사항 (Functional)
- FR1. 학과 정보를 등록·조회한다.
- FR2. 교수를 학과에 소속시켜 등록한다.
- FR3. 학생을 학과에 소속시켜 등록하고 재학상태를 관리한다.
- FR4. 과목을 개설하고 담당 교수·정원을 지정한다.
- FR5. 학생이 과목을 수강신청하고 성적을 기록한다.
- FR6. 조건별 조회·통계를 제공한다 (재학생 목록, 성적 등급, 수강 인원 등).
- FR7. 학기/연도별 신입생 목록을 조회하고 학과별 신입생 수를 집계한다. *(배경 문제: 신입생 오리엔테이션 준비 지연 → §2)*
- FR8. 학생별 총 이수학점을 기준으로 졸업 요건 충족 여부를 판별한다. *(배경 문제: 졸업 사정 수작업 재계산 → §2)*
- FR9. (선택/가점) 과목별 정원 대비 수강 여석·마감 여부를 조회한다.
- FR10. (선택/가점) 학생별 학점 가중 평점(GPA)을 산출한다.

> FR7·FR8은 design-prompt.md가 명시적으로 요구한 필수 조회이며, FR9·FR10은 "(선택) 실무에서 바로 쓸 법한 추가 조회" 예시로 제시된 가점 항목이다 (design-prompt.md 53~55행). v1에서는 이 구분이 뒤바뀌어 FR7·FR8이 누락되어 있었다.

### 3.2 데이터 요구사항 (관계 규칙 → ERD 근거)
- DR1. 학생은 반드시 하나의 학과에 속한다 → 학과 : 학생 = 1 : N
- DR2. 교수는 반드시 하나의 학과에 속한다 → 학과 : 교수 = 1 : N
- DR3. 과목은 한 명의 교수가 담당한다 → 교수 : 과목 = 1 : N
- DR4. 한 학생은 여러 과목을, 한 과목은 여러 학생을 가진다 → 학생 : 과목 = N : M → 교차 엔티티 **수강신청(enrollment)** 도입

### 3.3 제약 요구사항 (무결성 규칙 → DDL 제약 근거)
- CR1. 동일 학생이 같은 과목을 중복 수강 불가 → `UNIQUE(student_id, course_id)`
- CR2. 재학상태는 {재학, 휴학, 졸업}만 허용 → `CHECK`
- CR3. 교수 직급은 {조교수, 부교수, 정교수}만 허용 → `CHECK`
- CR4. 학점(credit)은 1~3, 성적(grade)은 0~100 → `CHECK`
- CR5. 학과명은 중복 불가 → `UNIQUE`
- CR6. 연락처·사무실 전화·성적은 미입력 가능 → `NULL` 허용 (COALESCE 데모 근거)
- CR7. 학번(student_no)은 표시용 식별자로 유일하되 PK로 쓰지 않는다 → `UNIQUE` 일반 컬럼
- CR8. 과목 정원(capacity)은 1 이상이어야 한다 → `CHECK (capacity > 0)`

### 3.4 설계 원칙 — 개인정보 비(非)식별키
- 모든 테이블의 PK는 개인정보와 무관한 대리키(surrogate key, SERIAL)로 둔다.
- 이름·생년월일·연락처·학번 등 개인 식별 가능 정보는 PK로 삼지 않는다 (노출·연동 시 재식별 위험 최소화).
- 학번처럼 업무상 유일해야 하는 값은 UNIQUE 일반 컬럼으로 표현하고 PK는 내부 대리키가 담당한다.

### 3.5 산정 기준 (design-prompt.md가 임의 결정 금지 지정 → 사용자 확정 값)

design-prompt.md는 "학점 스케일, 성적 범위 기준, 졸업 최소 이수 학점"을 임의로 정하지 말고 먼저 질문하도록 명시했다 (61행). 아래는 그 확정 값이다.

**성적 등급 환산표 (0~100점 → 9단계 등급 → 4.5 스케일 평점)**

| 점수 범위 | 등급 | 평점(GPA) |
|-----------|------|-----------|
| 95 이상 | A+ | 4.5 |
| 90~94 | A0 | 4.0 |
| 85~89 | B+ | 3.5 |
| 80~84 | B0 | 3.0 |
| 75~79 | C+ | 2.5 |
| 70~74 | C0 | 2.0 |
| 65~69 | D+ | 1.5 |
| 60~64 | D0 | 1.0 |
| 60 미만 | F | 0.0 |

**졸업 최소 이수학점**: 130학점.
**이수학점 인정 기준**: `grade IS NOT NULL AND grade >= 60`인 enrollment의 course.credit 합만 이수로 인정한다 (F는 재수강 대상이므로 이수학점에 미산입 — 실제 대학 학사 운영과 동일한 원칙).

**입학 학기 판별 기준** (FR7 신입생 집계용, `admission_date`는 DATE 컬럼이라 학기 정보가 별도 저장되지 않으므로 월 기준으로 도출): `EXTRACT(MONTH FROM admission_date)`가 1~8월이면 해당 연도 1학기 입학, 9~12월이면 해당 연도 2학기 입학으로 간주한다 (국내 대학 통상 3월/9월 학기 시작 관행).

## 4. 환경

- PostgreSQL 17.10 (Homebrew), 로컬 실행 중, 접속 계정 `iin-u`, 인코딩 UTF8
- ERD 도구: dbdiagram.io (DBML)
- 실행/스크린샷: DBeaver

## 5. 산출 구조

```
academic-management-db/
├─ sql/ddl.sql        # CREATE DATABASE/SCHEMA/TABLE (제약 조건 포함)
├─ sql/insert.sql     # 샘플 데이터 (각 테이블 10건+)
├─ sql/queries.sql    # 문항별 조회 쿼리 (Q1~Q10 필수 + Q11~Q12 선택)
├─ erd/academic.dbml  # dbdiagram.io 붙여넣기용 + 범례
└─ report/report.md   # 요구사항 + 스크린샷 자리 → PDF 변환
```

## 6. 데이터베이스 / 스키마

- 데이터베이스: `academic_db`
- 스키마: `academic`
- 재실행 대비: 스크립트는 초기화 후 재실행 가능해야 함 (`DROP TABLE IF EXISTS ... CASCADE` 를 FK 안전 순서로, 데이터 리셋은 `TRUNCATE ... RESTART IDENTITY CASCADE`)

## 7. 개념적 설계 — 요구사항으로부터 도출

3.2 데이터 요구사항과 3.3 제약 요구사항이 그대로 설계로 이어진다 (추적성).

```
DR1, DR2 (1:N) → department ↔ professor / student 에 FK dept_id
DR3      (1:N) → course.prof_id FK
DR4      (N:M) → enrollment 교차 테이블 (student_id + course_id FK)
CR1~CR8        → 각 테이블의 UNIQUE / CHECK / NULL 허용 제약
```

관계 개요:

```
학과 department ──┬── 교수 professor ──── 과목 course
                  └── 학생 student ──── 수강신청 enrollment ──── 과목 course
                                        (교차 테이블: 학생 × 과목, 다대다 해소)
```

## 8. 논리적/물리적 설계 (5개 테이블)

이 섹션은 `sql/ddl.sql`에 이미 구현된 스키마와 일치한다 (v2에서 스키마 변경 없음 — FR7·FR8은 기존 컬럼만으로 계산 가능하므로 컬럼 추가가 불필요하다는 것이 검토 결과다).

### 8.1 department (학과)
| 컬럼 | 타입 | 제약 | 근거 |
|------|------|------|------|
| dept_id | SERIAL | PK | |
| dept_name | VARCHAR | NOT NULL, UNIQUE | CR5 |
| office_phone | VARCHAR | NULL 허용 | CR6 |
| established_year | INT | | |

### 8.2 professor (교수)
| 컬럼 | 타입 | 제약 | 근거 |
|------|------|------|------|
| prof_id | SERIAL | PK | |
| prof_name | VARCHAR | NOT NULL | |
| dept_id | INT | FK → department(dept_id) | DR2 |
| title | VARCHAR | CHECK (조교수/부교수/정교수) | CR3 |
| hire_date | DATE | NOT NULL | 날짜 함수 데모 |

### 8.3 student (학생)
| 컬럼 | 타입 | 제약 | 근거 |
|------|------|------|------|
| student_id | SERIAL | PK (내부 대리키, 비노출) | 3.4 원칙 |
| student_no | VARCHAR | NOT NULL, UNIQUE (표시용 학번, 예: '2024001') | CR7 |
| student_name | VARCHAR | NOT NULL | |
| dept_id | INT | FK → department(dept_id) | DR1 |
| admission_date | DATE | NOT NULL | 날짜 함수 데모, FR7(신입생 판별) |
| birth_date | DATE | NOT NULL | 날짜 함수 데모 |
| phone | VARCHAR | NULL 허용 | CR6 |
| status | VARCHAR | CHECK (재학/휴학/졸업) | CR2 |

### 8.4 course (과목)
| 컬럼 | 타입 | 제약 | 근거 |
|------|------|------|------|
| course_id | SERIAL | PK | |
| course_name | VARCHAR | NOT NULL | |
| prof_id | INT | FK → professor(prof_id) | DR3 |
| credit | INT | CHECK (1 ~ 3) | CR4, FR8(이수학점 합산) |
| capacity | INT | NOT NULL, CHECK (> 0) | CR8, FR9 |
| semester | VARCHAR | 예: '2024-1' (WHERE 필터용) | |

### 8.5 enrollment (수강신청) — 교차 테이블
| 컬럼 | 타입 | 제약 | 근거 |
|------|------|------|------|
| enroll_id | SERIAL | PK | |
| student_id | INT | FK → student(student_id) | DR4 |
| course_id | INT | FK → course(course_id) | DR4 |
| enroll_date | DATE | NOT NULL | |
| grade | INT | NULL 허용, CHECK 0~100 | CR4, CR6, FR8(이수 판정), FR10(GPA) |
| — | — | **UNIQUE (student_id, course_id)** | CR1 |

## 9. 샘플 데이터 계획 (각 10건+, 데모 의도적 설계)

INSERT 순서: department → professor → student → course → enrollment (FK 안전 순서)

| 테이블 | 건수 | 의도적으로 심는 값 |
|--------|------|-------------------|
| department | 5 | 컴퓨터공학·전자공학·경영학·수학·영문학. office_phone 1~2개 NULL |
| professor | 6 | title 조교수/부교수/정교수 골고루, hire_date 2005~2020 분산 |
| student | 12 | status 재학 8·휴학 2·졸업 2, admission_date 2018~2024 분산(신입생 집계용으로 특정 연도·학기에 여러 명 몰리게 구성), birth_date 다양, phone 3명 NULL |
| course | 8 | credit 1~3 혼합, capacity 일부 정원=신청인원(마감)으로 여석 0 연출, semester 혼합 |
| enrollment | 16 | 학생×과목 다양 조합, grade 일부 NULL(수강중)·일부 60미만(F, 이수 미인정 검증용)·나머지 60~100 분산 |

## 10. 문항별 쿼리 세트 (리포트 문항 = 스크린샷 짝)

Q1~Q10은 design-prompt.md 필수 항목, Q11~Q12는 "(선택) 추가 조회" 가점 항목이다 (design-prompt.md 46~55행).

| 문항 | 실습 항목 | 쿼리 내용 | 검증 요구사항 |
|------|-----------|----------|--------------|
| Q1 | WHERE + ORDER BY | 재학생(status='재학')을 학과·학번 오름차순 조회 | FR6 |
| Q2 | WHERE 복합 조건 | 2021년 이후 입학 + 재학 상태 필터 | FR6 |
| Q3 | COALESCE | 학생 연락처, NULL이면 '연락처 미등록' 출력 | CR6 |
| Q4 | CASE WHEN | grade 점수 → 9단계 등급(A+~F) 컬럼 (§3.5 환산표) | FR5 |
| Q5 | 날짜 함수 | AGE(birth_date) 나이, EXTRACT 입학년도, 재학 경과년수 | FR6 |
| Q6 | 날짜 함수 2 | 교수 hire_date 기준 재직 연수 계산·정렬 | FR6 |
| Q7 | 교차 테이블 JOIN | enrollment ⋈ student ⋈ course ⋈ professor | DR4, FR6 |
| Q8 | 신입생 집계 (필수) | 특정 학기/연도 신입생 목록 + 학과별 신입생 수 GROUP BY | FR7 |
| Q9 | 졸업요건 판별 (필수) | 학생별 이수학점(grade≥60 합) 집계 → 130학점 이상이면 '졸업대상' CASE 표시 | FR8 |
| Q10 | JOIN + 집계 (선택) | 과목별 수강 인원, 학과별 재학생 수 GROUP BY | FR6 |
| Q11 | 정원·여석 (선택, JUMP풍) | 과목별 정원·신청인원·여석·마감여부 | FR9 |
| Q12 | GPA (선택, JUMP풍) | 학생별 학점 가중 평점(§3.5 환산표, 4.5 스케일) | FR10 |

과제 최소 요구는 Q1~Q9 (design-prompt.md 필수 조회 전 항목 충족). Q10~Q12는 가점 성격.

> Q9 관련 참고: §9 샘플 데이터의 과목 카탈로그는 8개(credit 1~3, 최대 취득 가능 총학점 약 23점)로 축소되어 있어, 130학점 기준을 실제로 충족하는 학생은 데모 데이터에 나타나지 않는다. 이는 정상이며, CASE 로직(충족/미충족 분기)이 올바르게 동작하는지가 검증 대상이다.

## 11. 제출물 워크플로우

### 11.1 제출물 1 — ERD (dbdiagram.io)
1. `erd/academic.dbml` 작성 → dbdiagram.io 붙여넣기
2. 테이블 배치 드래그로 관계선 겹침 제거 (배치 가이드 제공)
3. 범례 박스 추가: PK/FK 표기, `1 ──< N` 카디널리티, NOT NULL/UNIQUE 설명
4. PNG Export → 리포트 삽입

### 11.2 제출물 2 — 리포트 PDF (구성 순서)
1. **1. 문제 상황 정의** (§2)
2. **2. 요구사항 정의** (§3 기능/데이터/제약 + 3.5 산정 기준)
3. **3. ERD** (제출물 1 이미지)
4. **4. PostgreSQL 접속 결과** — DBeaver 연결 + CREATE DATABASE/SCHEMA 스크린샷
5. **5. 문항별 실습 결과** — Q1~Q9(필수) + Q10~Q12(선택) 각각 SQL 블록 + DBeaver 결과 스크린샷
6. DBeaver에서 ddl→insert→queries 순서 실행하며 스크린샷 캡처 후 Markdown → PDF 변환

## 12. 작업 순서 (요약)

1. `sql/ddl.sql` — DB/스키마/테이블 생성 (제약 포함, 변경 없음) → DBeaver 실행 확인
2. `sql/insert.sql` — 샘플 데이터 (신입생 집계·졸업판별 검증용 값 포함) → 건수 확인
3. `sql/queries.sql` — Q1~Q9(필수) + Q10~Q12(선택) → 결과 정상 확인
4. `erd/academic.dbml` — dbdiagram.io 렌더 + 범례 + PNG Export
5. `report/report.md` — 문제정의 + 요구사항 + 스크린샷 채우기 → PDF 변환
