# 학사 관리 시스템 DB 구현 계획

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** PostgreSQL 학사 관리 시스템의 DDL/DML/쿼리 스크립트, ERD(DBML), 리포트 골격을 완성해 과제 산출물 2종(ERD, 리포트 PDF)을 만들 수 있게 한다.

**Architecture:** `academic_db` 데이터베이스 / `academic` 스키마에 5개 테이블(department·professor·student·course·enrollment)을 만든다. 스크립트는 `sql/ddl.sql` → `insert.sql` → `queries.sql` 순서로 실행하며, 각 단계는 재실행 가능하도록 작성한다. ERD는 dbdiagram.io용 DBML로, 리포트는 스크린샷을 끼워넣는 Markdown 골격으로 만든다.

**Tech Stack:** PostgreSQL 17.10, psql(검증)/DBeaver(리포트 스크린샷), dbdiagram.io(DBML)

## Global Constraints

- 커밋 메시지는 한국어 + Conventional Commits 접두사, co-author 트레일러 절대 금지
- 모든 테이블 최소 10건 이상 데이터 (student·enrollment는 12/16건)
- 모든 객체는 `academic` 스키마 하위에 생성
- COALESCE 데모용 NULL: department.office_phone, student.phone, enrollment.grade 에 의도적으로 존재
- CHECK 제약: professor.title ∈ {조교수,부교수,정교수}, student.status ∈ {재학,휴학,졸업}, course.credit ∈ 1~3
- UNIQUE 제약: enrollment(student_id, course_id)
- 스크립트 실행 검증은 psql로 수행: `psql -d postgres -f ...`(DDL), 이후 `psql -d academic_db -f ...`

---

## File Structure

- `sql/ddl.sql` — DROP/CREATE DATABASE, SCHEMA, 5개 테이블 (제약 포함)
- `sql/insert.sql` — 5개 테이블 샘플 데이터
- `sql/queries.sql` — 문항별 조회 쿼리 Q1~Q8
- `erd/academic.dbml` — dbdiagram.io 붙여넣기용 스키마 + 범례 Note
- `report/report.md` — 요구사항 + 접속결과 + 문항별 결과(스크린샷 자리) 골격

---

### Task 1: DDL 스크립트 (DB/스키마/테이블 생성)

**Files:**
- Create: `sql/ddl.sql`

**Interfaces:**
- Produces: `academic_db` DB, `academic` 스키마, 테이블 department/professor/student/course/enrollment 및 위 Global Constraints의 모든 제약. 이후 Task 2·3이 이 스키마·컬럼명에 의존한다.

- [ ] **Step 1: `sql/ddl.sql` 작성**

```sql
-- ============================================================
-- ddl.sql : 학사 관리 시스템 DDL
-- 실행 방법
--   psql:    psql -d postgres -f sql/ddl.sql   (\c 로 자동 전환됨)
--   DBeaver: 아래 CREATE DATABASE 줄만 먼저 실행 → academic_db 연결로 전환 →
--            SET search_path 이하를 실행 (DBeaver는 \c 미지원)
-- ============================================================

-- 재실행 가능하도록 기존 DB 제거 후 재생성 (postgres DB에 연결된 상태에서 실행)
DROP DATABASE IF EXISTS academic_db;
CREATE DATABASE academic_db;

\c academic_db

CREATE SCHEMA IF NOT EXISTS academic;
SET search_path TO academic;

-- FK 안전 순서로 DROP
DROP TABLE IF EXISTS enrollment CASCADE;
DROP TABLE IF EXISTS course CASCADE;
DROP TABLE IF EXISTS student CASCADE;
DROP TABLE IF EXISTS professor CASCADE;
DROP TABLE IF EXISTS department CASCADE;

-- 학과
CREATE TABLE department (
    dept_id          SERIAL PRIMARY KEY,
    dept_name        VARCHAR(50) NOT NULL UNIQUE,
    office_phone     VARCHAR(20),                  -- NULL 허용 (COALESCE 데모)
    established_year INT
);

-- 교수
CREATE TABLE professor (
    prof_id   SERIAL PRIMARY KEY,
    prof_name VARCHAR(30) NOT NULL,
    dept_id   INT NOT NULL REFERENCES department(dept_id),
    title     VARCHAR(10) NOT NULL CHECK (title IN ('조교수','부교수','정교수')),
    hire_date DATE NOT NULL
);

-- 학생
-- student_id(대리키)를 PK로, 학번(student_no)은 개인정보성 식별자이므로 PK가 아닌 UNIQUE 일반 컬럼으로 둔다
CREATE TABLE student (
    student_id     SERIAL PRIMARY KEY,             -- 내부 대리키(비노출)
    student_no     VARCHAR(10) NOT NULL UNIQUE,    -- 표시용 학번, 예: '2024001'
    student_name   VARCHAR(30) NOT NULL,
    dept_id        INT NOT NULL REFERENCES department(dept_id),
    admission_date DATE NOT NULL,
    birth_date     DATE NOT NULL,
    phone          VARCHAR(20),                    -- NULL 허용 (COALESCE 데모)
    status         VARCHAR(10) NOT NULL CHECK (status IN ('재학','휴학','졸업'))
);

-- 과목
CREATE TABLE course (
    course_id   SERIAL PRIMARY KEY,
    course_name VARCHAR(50) NOT NULL,
    prof_id     INT NOT NULL REFERENCES professor(prof_id),
    credit      INT NOT NULL CHECK (credit BETWEEN 1 AND 3),
    capacity    INT NOT NULL CHECK (capacity > 0),  -- 수강 정원 (여석 계산용, JUMP풍)
    semester    VARCHAR(10) NOT NULL                -- 예: '2024-1'
);

-- 수강신청 (교차 테이블: 학생 × 과목)
CREATE TABLE enrollment (
    enroll_id   SERIAL PRIMARY KEY,
    student_id  INT NOT NULL REFERENCES student(student_id),
    course_id   INT NOT NULL REFERENCES course(course_id),
    enroll_date DATE NOT NULL,
    grade       INT CHECK (grade BETWEEN 0 AND 100),  -- NULL=수강중 (COALESCE/CASE 데모)
    UNIQUE (student_id, course_id)                    -- 동일 과목 중복 수강 방지
);
```

- [ ] **Step 2: 실행하여 테이블 생성 확인**

Run:
```bash
psql -d postgres -f sql/ddl.sql
psql -d academic_db -c "\dt academic.*"
```
(주의: `\dt` 같은 psql 메타명령은 `-c` 안에서 SQL(`SET ...;`)과 섞으면 동작하지 않으므로 단독으로 실행한다)
Expected: department, professor, student, course, enrollment 5개 테이블 목록 출력

- [ ] **Step 3: 커밋**

```bash
git add sql/ddl.sql
git commit -m "feat: 학사 관리 DDL 스크립트 추가 (DB/스키마/5개 테이블)"
```

---

### Task 2: 샘플 데이터 INSERT

**Files:**
- Create: `sql/insert.sql`

**Interfaces:**
- Consumes: Task 1의 테이블·컬럼·제약
- Produces: department 5 / professor 6 / student 12 / course 8 / enrollment 16 건. status·grade·phone 분포는 Global Constraints대로.

- [ ] **Step 1: `sql/insert.sql` 작성**

```sql
-- ============================================================
-- insert.sql : 샘플 데이터 (실행: psql -d academic_db -f sql/insert.sql)
-- ============================================================
SET search_path TO academic;

-- 재실행 가능하도록 초기화 (자식→부모 순서로 TRUNCATE, ID 재시작)
TRUNCATE enrollment, course, student, professor, department RESTART IDENTITY CASCADE;

-- 학과 (office_phone 일부 NULL)
INSERT INTO department (dept_name, office_phone, established_year) VALUES
  ('컴퓨터공학', '02-1234-0001', 1985),
  ('전자공학',   '02-1234-0002', 1980),
  ('경영학',     NULL,           1975),
  ('수학',       '02-1234-0004', 1970),
  ('영문학',     NULL,           1972);

-- 교수 (title 골고루, hire_date 분산)
INSERT INTO professor (prof_name, dept_id, title, hire_date) VALUES
  ('김철수', 1, '정교수', '2005-03-01'),
  ('이영희', 1, '부교수', '2012-09-01'),
  ('박민수', 2, '조교수', '2018-03-01'),
  ('최지현', 3, '정교수', '2008-03-01'),
  ('정한나', 4, '부교수', '2015-09-01'),
  ('오세훈', 5, '조교수', '2020-03-01');

-- 학생 (학번 student_no = 입학년도+일련번호, 재학8/휴학2/졸업2, phone 3명 NULL)
INSERT INTO student (student_no, student_name, dept_id, admission_date, birth_date, phone, status) VALUES
  ('2019001', '홍길동',   1, '2019-03-02', '2000-05-14', '010-1111-0001', '재학'),
  ('2020001', '김유신',   1, '2020-03-02', '2001-07-22', NULL,            '재학'),
  ('2021001', '신사임당', 2, '2021-03-02', '2002-01-30', '010-1111-0003', '재학'),
  ('2018001', '이순신',   2, '2018-03-02', '1999-11-11', '010-1111-0004', '졸업'),
  ('2022001', '강감찬',   3, '2022-03-02', '2003-03-03', NULL,            '재학'),
  ('2023001', '유관순',   3, '2023-03-02', '2004-08-19', '010-1111-0006', '재학'),
  ('2020002', '안중근',   4, '2020-03-02', '2001-12-25', '010-1111-0007', '휴학'),
  ('2019002', '윤봉길',   4, '2019-03-02', '2000-02-29', '010-1111-0008', '재학'),
  ('2024001', '김구',     5, '2024-03-02', '2005-06-06', NULL,            '재학'),
  ('2021002', '서재필',   5, '2021-03-02', '2002-09-09', '010-1111-0010', '재학'),
  ('2018002', '나혜석',   1, '2018-03-02', '1999-04-04', '010-1111-0011', '졸업'),
  ('2022002', '전형필',   2, '2022-03-02', '2003-10-10', '010-1111-0012', '휴학');

-- 과목 (credit·capacity·semester 혼합. capacity는 일부를 신청인원과 같게 두어 '마감(여석0)' 연출)
INSERT INTO course (course_name, prof_id, credit, capacity, semester) VALUES
  ('자료구조',       1, 3,  3, '2024-1'),   -- 신청 3/정원 3 → 마감
  ('운영체제',       2, 3, 30, '2024-2'),
  ('회로이론',       3, 3,  2, '2024-1'),   -- 신청 1/정원 2 → 여석 1
  ('경영학원론',     4, 3, 40, '2024-1'),
  ('선형대수',       5, 3,  3, '2024-2'),   -- 신청 3/정원 3 → 마감
  ('영미문학개론',   6, 2, 25, '2025-1'),
  ('데이터베이스',   1, 3,  5, '2025-1'),   -- 신청 3/정원 5 → 여석 2
  ('알고리즘',       2, 3,  2, '2024-2');   -- 신청 2/정원 2 → 마감

-- 수강신청 (grade 일부 NULL=수강중, 점수 분산)
INSERT INTO enrollment (student_id, course_id, enroll_date, grade) VALUES
  ( 1, 1, '2024-03-02', 95),
  ( 1, 7, '2025-03-02', NULL),
  ( 2, 1, '2024-03-02', 88),
  ( 2, 8, '2024-09-01', 76),
  ( 3, 3, '2024-03-02', 91),
  ( 3, 5, '2024-09-01', NULL),
  ( 4, 1, '2024-03-02', 82),
  ( 5, 4, '2024-03-02', 67),
  ( 6, 4, '2024-03-02', 55),
  ( 7, 5, '2024-09-01', 73),
  ( 8, 5, '2024-09-01', 84),
  ( 9, 6, '2025-03-02', NULL),
  (10, 6, '2025-03-02', 90),
  ( 1, 8, '2024-09-01', 78),
  ( 3, 7, '2025-03-02', NULL),
  ( 2, 7, '2025-03-02', NULL);
```

- [ ] **Step 2: 실행하여 건수 확인**

Run:
```bash
psql -d academic_db -f sql/insert.sql
psql -d academic_db -c "SET search_path TO academic;
SELECT 'department' t, count(*) FROM department
UNION ALL SELECT 'professor', count(*) FROM professor
UNION ALL SELECT 'student', count(*) FROM student
UNION ALL SELECT 'course', count(*) FROM course
UNION ALL SELECT 'enrollment', count(*) FROM enrollment;"
```
Expected: department 5, professor 6, student 12, course 8, enrollment 16

- [ ] **Step 3: 커밋**

```bash
git add sql/insert.sql
git commit -m "feat: 학사 관리 샘플 데이터 INSERT 스크립트 추가"
```

---

### Task 3: 문항별 조회 쿼리 (Q1~Q8)

**Files:**
- Create: `sql/queries.sql`

**Interfaces:**
- Consumes: Task 1·2의 스키마와 데이터

- [ ] **Step 1: `sql/queries.sql` 작성**

```sql
-- ============================================================
-- queries.sql : 문항별 실습 쿼리 (실행: psql -d academic_db -f sql/queries.sql)
-- 리포트에서는 각 문항의 SQL + 실행 결과 스크린샷을 한 쌍으로 넣는다.
-- ============================================================
SET search_path TO academic;

-- Q1) WHERE + ORDER BY : 재학생을 학과·학번 오름차순 조회 (학번=student_no 노출, 내부 PK는 비노출)
SELECT student_no, student_name, dept_id, status
FROM student
WHERE status = '재학'
ORDER BY dept_id ASC, student_no ASC;

-- Q2) 복합 WHERE : 2021년 이후 입학한 재학생
SELECT student_no, student_name, admission_date, status
FROM student
WHERE admission_date >= DATE '2021-01-01'
  AND status = '재학'
ORDER BY admission_date;

-- Q3) COALESCE : 연락처 없으면 '연락처 미등록'
SELECT student_no, student_name,
       COALESCE(phone, '연락처 미등록') AS phone
FROM student
ORDER BY student_no;

-- Q4) CASE WHEN : 성적 점수 → 등급 (NULL=수강중)
SELECT e.enroll_id, s.student_name, c.course_name, e.grade,
       CASE WHEN e.grade IS NULL THEN '수강중'
            WHEN e.grade >= 90 THEN 'A'
            WHEN e.grade >= 80 THEN 'B'
            WHEN e.grade >= 70 THEN 'C'
            WHEN e.grade >= 60 THEN 'D'
            ELSE 'F' END AS letter_grade
FROM enrollment e
JOIN student s ON e.student_id = s.student_id
JOIN course  c ON e.course_id  = c.course_id
ORDER BY e.enroll_id;

-- Q5) 날짜 함수 : 나이, 입학년도, 재학 경과년수
SELECT student_no, student_name, birth_date,
       EXTRACT(YEAR FROM AGE(birth_date))::INT              AS age,
       EXTRACT(YEAR FROM admission_date)::INT               AS admission_year,
       EXTRACT(YEAR FROM AGE(CURRENT_DATE, admission_date))::INT AS years_enrolled
FROM student
ORDER BY student_no;

-- Q6) 날짜 함수 2 : 교수 재직 연수 계산·정렬
SELECT prof_id, prof_name, title, hire_date,
       EXTRACT(YEAR FROM AGE(CURRENT_DATE, hire_date))::INT AS years_of_service
FROM professor
ORDER BY years_of_service DESC;

-- Q7) 교차 테이블 JOIN : 학생·학과·과목·담당교수·성적
SELECT s.student_name, d.dept_name, c.course_name,
       p.prof_name AS professor,
       COALESCE(e.grade::text, '미입력') AS grade
FROM enrollment e
JOIN student    s ON e.student_id = s.student_id
JOIN department d ON s.dept_id    = d.dept_id
JOIN course     c ON e.course_id  = c.course_id
JOIN professor  p ON c.prof_id    = p.prof_id
ORDER BY s.student_name, c.course_name;

-- Q8) JOIN + 집계 (선택/가점)
-- (8-1) 과목별 수강 인원
SELECT c.course_name, COUNT(e.enroll_id) AS enrolled_count
FROM course c
LEFT JOIN enrollment e ON c.course_id = e.course_id
GROUP BY c.course_name
ORDER BY enrolled_count DESC, c.course_name;

-- (8-2) 학과별 재학생 수
SELECT d.dept_name, COUNT(s.student_id) AS enrolled_students
FROM department d
LEFT JOIN student s ON d.dept_id = s.dept_id AND s.status = '재학'
GROUP BY d.dept_name
ORDER BY enrolled_students DESC, d.dept_name;

-- Q9) JUMP풍 : 과목별 정원·신청인원·여석·마감여부
SELECT c.course_name, c.capacity AS 정원,
       COUNT(e.enroll_id) AS 신청인원,
       c.capacity - COUNT(e.enroll_id) AS 여석,
       CASE WHEN c.capacity - COUNT(e.enroll_id) <= 0 THEN '마감'
            ELSE '신청가능' END AS 신청상태
FROM course c
LEFT JOIN enrollment e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name, c.capacity
ORDER BY 여석 ASC, c.course_name;

-- Q10) JUMP풍 : 학생별 학점 가중 평점(GPA, 4.5 스케일). 성적 입력된 과목만 반영
SELECT s.student_no, s.student_name,
       SUM(c.credit) AS 취득학점,
       ROUND(
         SUM(
           CASE WHEN e.grade >= 95 THEN 4.5
                WHEN e.grade >= 90 THEN 4.0
                WHEN e.grade >= 85 THEN 3.5
                WHEN e.grade >= 80 THEN 3.0
                WHEN e.grade >= 75 THEN 2.5
                WHEN e.grade >= 70 THEN 2.0
                WHEN e.grade >= 65 THEN 1.5
                WHEN e.grade >= 60 THEN 1.0
                ELSE 0 END * c.credit
         ) / SUM(c.credit), 2) AS gpa
FROM enrollment e
JOIN student s ON e.student_id = s.student_id
JOIN course  c ON e.course_id  = c.course_id
WHERE e.grade IS NOT NULL
GROUP BY s.student_id, s.student_no, s.student_name
ORDER BY gpa DESC;
```

- [ ] **Step 2: 실행하여 모든 문항이 오류 없이 결과를 내는지 확인**

Run: `psql -d academic_db -f sql/queries.sql`
Expected: Q1~Q10이 순서대로 실행되고 에러 없이 결과 테이블 출력 (Q1 재학생 8행, Q3 12행 중 3행이 '연락처 미등록', Q4 letter_grade에 '수강중' 5건, Q9 자료구조·선형대수·알고리즘이 '마감', Q10 GPA 내림차순)

- [ ] **Step 3: 커밋**

```bash
git add sql/queries.sql
git commit -m "feat: 문항별 실습 조회 쿼리(Q1~Q8) 추가"
```

---

### Task 4: ERD DBML (dbdiagram.io + 범례)

**Files:**
- Create: `erd/academic.dbml`

**Interfaces:**
- Consumes: Task 1의 스키마 구조(테이블·컬럼·FK)와 1:1로 일치해야 함

- [ ] **Step 1: `erd/academic.dbml` 작성**

```dbml
// dbdiagram.io 에 붙여넣어 렌더링 → PNG Export 후 리포트에 삽입
// Project 이름/설명은 다이어그램 상단에 표시됨

Project academic_management {
  Note: '학사 관리 시스템 ERD'
}

Table department {
  dept_id integer [pk, increment]
  dept_name varchar [not null, unique]
  office_phone varchar [note: 'NULL 허용']
  established_year integer
}

Table professor {
  prof_id integer [pk, increment]
  prof_name varchar [not null]
  dept_id integer [not null, ref: > department.dept_id]
  title varchar [not null, note: '조교수/부교수/정교수']
  hire_date date [not null]
}

Table student {
  student_id integer [pk, increment, note: '내부 대리키(비노출)']
  student_no varchar [not null, unique, note: '표시용 학번, 개인정보성이라 PK로 쓰지 않음']
  student_name varchar [not null]
  dept_id integer [not null, ref: > department.dept_id]
  admission_date date [not null]
  birth_date date [not null]
  phone varchar [note: 'NULL 허용']
  status varchar [not null, note: '재학/휴학/졸업']
}

Table course {
  course_id integer [pk, increment]
  course_name varchar [not null]
  prof_id integer [not null, ref: > professor.prof_id]
  credit integer [not null, note: '1~3']
  capacity integer [not null, note: '수강 정원 (여석 계산용)']
  semester varchar [not null, note: '예: 2024-1']
}

Table enrollment {
  enroll_id integer [pk, increment]
  student_id integer [not null, ref: > student.student_id]
  course_id integer [not null, ref: > course.course_id]
  enroll_date date [not null]
  grade integer [note: 'NULL=수강중, 0~100']

  Indexes {
    (student_id, course_id) [unique, note: '동일 과목 중복 수강 방지']
  }
}

// ── 범례(Legend) ─────────────────────────────
// dbdiagram에서는 아래 TableNote 를 별도 박스로 배치해 범례로 사용
Table LEGEND_범례 {
  기호 varchar [note: '설명']
  Note: '''
  [범례]
  - pk : 기본키(Primary Key)
  - ref: > : 외래키(Foreign Key), 화살표가 참조 대상(1) 쪽을 향함
  - 관계 표기: 1 ──< N (한 학과에 여러 학생/교수, 한 교수에 여러 과목)
  - 학생 × 과목 다대다 → enrollment 교차 테이블로 해소
  - not null / unique : 필수·유일 제약
  - PK는 개인정보와 무관한 대리키(SERIAL). 학번은 UNIQUE 일반 컬럼(PK 아님)
  '''
}
```

- [ ] **Step 2: 수동 검증 (dbdiagram.io)**

dbdiagram.io 에 붙여넣어 5개 테이블 + 관계선이 렌더링되는지 확인. 테이블을 드래그해 관계선 겹침을 없앤 뒤(department를 중앙, professor/student를 좌우, course·enrollment를 우측 흐름) PNG Export. LEGEND 박스는 다이어그램 빈 공간에 배치.
Expected: department→professor, department→student, professor→course, student→enrollment, course→enrollment 관계선이 겹치지 않게 표시됨

- [ ] **Step 3: 커밋**

```bash
git add erd/academic.dbml
git commit -m "feat: dbdiagram.io용 ERD DBML + 범례 추가"
```

---

### Task 5: 리포트 골격 (Markdown → PDF)

**Files:**
- Create: `report/report.md`

**Interfaces:**
- Consumes: Task 3의 문항 목록(Q1~Q8), Task 4의 ERD 이미지

- [ ] **Step 1: `report/report.md` 작성**

```markdown
# 학사 관리 시스템 실습 리포트

## 1. 문제 상황 정의
대학 학사 업무에서 학과·교수·학생·과목·수강신청 정보가 흩어져 관리되면 다음 문제가 발생한다.
- 학생의 학과 소속·수강 현황을 한눈에 파악하기 어렵다
- 같은 과목 중복 수강신청이 걸러지지 않는다
- 성적·재학상태(재학/휴학/졸업)가 체계적으로 기록되지 않아 조회·통계가 불가능하다
- 담당 교수와 과목의 연결이 명확하지 않다

→ 해결: 관계형 DB로 통합해 무결성을 보장하고 필요한 조회·통계를 SQL로 즉시 제공한다.

## 2. 요구사항 정의

### 2.1 기능 요구사항
- FR1. 학과 등록·조회  / FR2. 교수를 학과에 소속시켜 등록
- FR3. 학생을 학과에 소속시켜 등록하고 재학상태 관리
- FR4. 과목 개설 및 담당 교수 지정  / FR5. 수강신청 및 성적 기록
- FR6. 조건별 조회·통계 제공

### 2.2 데이터 요구사항 (관계)
- DR1. 학과 : 학생 = 1 : N  / DR2. 학과 : 교수 = 1 : N
- DR3. 교수 : 과목 = 1 : N
- DR4. 학생 : 과목 = N : M → 수강신청(enrollment) 교차 테이블로 해소

### 2.3 제약 요구사항 (무결성)
- CR1. 동일 학생·동일 과목 중복 수강 불가 (UNIQUE)
- CR2. 재학상태 ∈ {재학,휴학,졸업}  / CR3. 직급 ∈ {조교수,부교수,정교수}
- CR4. 학점 1~3, 성적 0~100  / CR5. 학과명 UNIQUE  / CR6. 연락처·전화·성적 NULL 허용

## 3. ERD
![ERD](../erd/academic.png)  <!-- dbdiagram.io Export PNG 를 erd/academic.png 로 저장 -->

## 4. PostgreSQL 접속 결과

<!-- (스크린샷) DBeaver 연결 성공 화면 -->
<!-- (스크린샷) CREATE DATABASE academic_db; / CREATE SCHEMA academic; 실행 결과 -->

## 5. 문항별 실습 결과

### Q1. 재학생 조회 (WHERE + ORDER BY)
```sql
SELECT student_no, student_name, dept_id, status
FROM academic.student
WHERE status = '재학'
ORDER BY dept_id ASC, student_no ASC;
```
<!-- (스크린샷) 실행 결과 -->

### Q2. 2021년 이후 입학 재학생 (복합 WHERE)
```sql
SELECT student_no, student_name, admission_date, status
FROM academic.student
WHERE admission_date >= DATE '2021-01-01' AND status = '재학'
ORDER BY admission_date;
```
<!-- (스크린샷) 실행 결과 -->

### Q3. 연락처 COALESCE 처리
```sql
SELECT student_no, student_name, COALESCE(phone, '연락처 미등록') AS phone
FROM academic.student ORDER BY student_no;
```
<!-- (스크린샷) 실행 결과 -->

### Q4. 성적 등급 변환 (CASE WHEN)
```sql
SELECT e.enroll_id, s.student_name, c.course_name, e.grade,
       CASE WHEN e.grade IS NULL THEN '수강중'
            WHEN e.grade >= 90 THEN 'A' WHEN e.grade >= 80 THEN 'B'
            WHEN e.grade >= 70 THEN 'C' WHEN e.grade >= 60 THEN 'D'
            ELSE 'F' END AS letter_grade
FROM academic.enrollment e
JOIN academic.student s ON e.student_id = s.student_id
JOIN academic.course  c ON e.course_id  = c.course_id
ORDER BY e.enroll_id;
```
<!-- (스크린샷) 실행 결과 -->

### Q5. 나이·입학년도·재학년수 (날짜 함수)
```sql
SELECT student_no, student_name, birth_date,
       EXTRACT(YEAR FROM AGE(birth_date))::INT AS age,
       EXTRACT(YEAR FROM admission_date)::INT AS admission_year,
       EXTRACT(YEAR FROM AGE(CURRENT_DATE, admission_date))::INT AS years_enrolled
FROM academic.student ORDER BY student_no;
```
<!-- (스크린샷) 실행 결과 -->

### Q6. 교수 재직 연수 (날짜 함수)
```sql
SELECT prof_id, prof_name, title, hire_date,
       EXTRACT(YEAR FROM AGE(CURRENT_DATE, hire_date))::INT AS years_of_service
FROM academic.professor ORDER BY years_of_service DESC;
```
<!-- (스크린샷) 실행 결과 -->

### Q7. 수강신청 교차 테이블 JOIN
```sql
SELECT s.student_name, d.dept_name, c.course_name, p.prof_name AS professor,
       COALESCE(e.grade::text, '미입력') AS grade
FROM academic.enrollment e
JOIN academic.student    s ON e.student_id = s.student_id
JOIN academic.department d ON s.dept_id    = d.dept_id
JOIN academic.course     c ON e.course_id  = c.course_id
JOIN academic.professor  p ON c.prof_id    = p.prof_id
ORDER BY s.student_name, c.course_name;
```
<!-- (스크린샷) 실행 결과 -->

### Q8. 집계 (선택)
```sql
-- 과목별 수강 인원
SELECT c.course_name, COUNT(e.enroll_id) AS enrolled_count
FROM academic.course c LEFT JOIN academic.enrollment e ON c.course_id = e.course_id
GROUP BY c.course_name ORDER BY enrolled_count DESC, c.course_name;
-- 학과별 재학생 수
SELECT d.dept_name, COUNT(s.student_id) AS enrolled_students
FROM academic.department d LEFT JOIN academic.student s
     ON d.dept_id = s.dept_id AND s.status = '재학'
GROUP BY d.dept_name ORDER BY enrolled_students DESC, d.dept_name;
```
<!-- (스크린샷) 실행 결과 -->

### Q9. 수강 여석·마감 여부 (JUMP풍)
```sql
SELECT c.course_name, c.capacity AS 정원,
       COUNT(e.enroll_id) AS 신청인원,
       c.capacity - COUNT(e.enroll_id) AS 여석,
       CASE WHEN c.capacity - COUNT(e.enroll_id) <= 0 THEN '마감'
            ELSE '신청가능' END AS 신청상태
FROM academic.course c
LEFT JOIN academic.enrollment e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name, c.capacity
ORDER BY 여석 ASC, c.course_name;
```
<!-- (스크린샷) 실행 결과 -->

### Q10. 학생별 평점 GPA (JUMP풍)
```sql
SELECT s.student_no, s.student_name,
       SUM(c.credit) AS 취득학점,
       ROUND(SUM(
         CASE WHEN e.grade >= 95 THEN 4.5 WHEN e.grade >= 90 THEN 4.0
              WHEN e.grade >= 85 THEN 3.5 WHEN e.grade >= 80 THEN 3.0
              WHEN e.grade >= 75 THEN 2.5 WHEN e.grade >= 70 THEN 2.0
              WHEN e.grade >= 65 THEN 1.5 WHEN e.grade >= 60 THEN 1.0
              ELSE 0 END * c.credit) / SUM(c.credit), 2) AS gpa
FROM academic.enrollment e
JOIN academic.student s ON e.student_id = s.student_id
JOIN academic.course  c ON e.course_id  = c.course_id
WHERE e.grade IS NOT NULL
GROUP BY s.student_id, s.student_no, s.student_name
ORDER BY gpa DESC;
```
<!-- (스크린샷) 실행 결과 -->
```

- [ ] **Step 2: PDF 변환 확인**

VS Code "Markdown PDF" 확장 또는 브라우저 인쇄로 `report/report.pdf` 생성. 스크린샷 자리(주석)에 DBeaver 캡처를 채운 뒤 변환한다.
Expected: 요구사항·접속결과·Q1~Q8 문항이 모두 포함된 PDF (문항마다 SQL + 결과 스크린샷)

- [ ] **Step 3: 커밋**

```bash
git add report/report.md
git commit -m "docs: 실습 리포트 골격(요구사항+문항별 결과) 추가"
```

---

## 실행 후 남는 수작업 (사람이 직접)

1. dbdiagram.io에서 DBML 붙여넣기 → 관계선 정리 → `erd/academic.png` Export
2. DBeaver 연결 + `ddl→insert→queries` 실행하며 각 문항 결과 스크린샷 캡처
3. `report/report.md`의 `<!-- 스크린샷 -->` 자리에 이미지 삽입 → PDF 변환

## Self-Review 결과
- Spec의 5개 테이블·제약·문항(WHERE/COALESCE/CASE/날짜/JOIN)·산출물 구조 모두 Task로 커버됨
- 플레이스홀더 없음(모든 SQL 전체 포함), Task 간 컬럼·테이블명 일관
- DDL의 CHECK/UNIQUE/FK가 Global Constraints와 일치
