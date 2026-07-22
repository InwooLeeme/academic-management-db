# 학사 관리 시스템 DB 구현 계획 (Plan v2)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `docs/superpowers/specs/2026-07-22-academic-management-db-design-2.md` (Spec v2)에 정의된 요구사항 — 특히 v1에서 누락되었던 FR7(신입생 집계)·FR8(졸업요건 판별) — 을 반영해 샘플 데이터, 문항별 쿼리(Q1~Q12), ERD, 리포트를 완성한다.

**Architecture:** `sql/ddl.sql`(기존, 변경 없음) → `sql/insert.sql`(신규) → `sql/queries.sql`(신규, Q1~Q12) 순서로 실행한다. ERD는 `erd/academic.dbml`(신규, dbdiagram.io용), 리포트는 기존 `report/report.md`를 Spec v2 기준(FR7·FR8·CR8, Q1~Q12, 9단계 등급)으로 갱신한다. 모든 단계는 psql 실행 검증 + DBeaver 실행·캡처 절차를 함께 기술한다.

**Tech Stack:** PostgreSQL 17.10, psql(검증)/DBeaver(리포트 스크린샷), dbdiagram.io(DBML)

## Global Constraints

- 커밋 메시지는 한국어 + Conventional Commits 접두사, co-author 트레일러 절대 금지
- 모든 테이블 최소 10건 이상 데이터 (student 12 / enrollment 16건)
- 모든 객체는 `academic` 스키마 하위에 생성
- COALESCE 데모용 NULL: department.office_phone, student.phone, enrollment.grade 에 의도적으로 존재
- CHECK 제약: professor.title ∈ {조교수,부교수,정교수}, student.status ∈ {재학,휴학,졸업}, course.credit ∈ 1~3, course.capacity > 0, enrollment.grade ∈ 0~100
- UNIQUE 제약: department.dept_name, student.student_no, enrollment(student_id, course_id)
- 성적 등급 환산표(Spec v2 §3.5): A+(95↑,4.5) A0(90↑,4.0) B+(85↑,3.5) B0(80↑,3.0) C+(75↑,2.5) C0(70↑,2.0) D+(65↑,1.5) D0(60↑,1.0) F(60미만,0.0)
- 졸업 최소 이수학점 130, 이수 인정 기준: `grade IS NOT NULL AND grade >= 60`
- 입학 학기 판별: `EXTRACT(MONTH FROM admission_date)` 1~8월=1학기, 9~12월=2학기
- 스크립트 실행 검증은 psql로 수행: `psql -d postgres -f ...`(DDL), 이후 `psql -d academic_db -f ...`
- 리포트 스크린샷은 `report/screenshots/` 아래 `qN.png` 형식으로 저장하고 `report/report.md`의 `〔📷 스크린샷: ...〕` 자리를 실제 이미지 링크로 교체한다

---

## File Structure

- `sql/ddl.sql` — 기존 파일, **변경 없음** (Spec v2 §8과 이미 일치 확인됨)
- `sql/insert.sql` — 5개 테이블 샘플 데이터 (신규)
- `sql/queries.sql` — 문항별 조회 쿼리 Q1~Q12 (신규)
- `erd/academic.dbml` — dbdiagram.io 붙여넣기용 스키마 + 범례 Note (신규)
- `report/report.md` — 기존 파일을 Spec v2 기준으로 갱신 (요구사항 FR7·FR8·CR8 반영, Q1~Q12 재구성)
- `report/screenshots/` — DBeaver 캡처 이미지 저장 디렉터리 (신규)

---

### Task 1: DDL 검증 + 접속 스크린샷

**Files:**
- Modify: 없음 (기존 `sql/ddl.sql` 확인만)
- Create: `report/screenshots/` 디렉터리, `q00_connect.png`, `q00_ddl.png`

**Interfaces:**
- Consumes: `sql/ddl.sql` (기존)
- Produces: `academic_db` DB / `academic` 스키마 / 5개 테이블. 이후 모든 Task가 이 스키마에 의존한다.

- [ ] **Step 1: DDL 재실행하여 스키마가 Spec v2 §8과 일치하는지 확인**

실행 방법 (터미널):
```bash
psql -d postgres -f sql/ddl.sql
psql -d academic_db -c "\dt academic.*"
```
Expected: `department, professor, student, course, enrollment` 5개 테이블 목록 출력. (주의: `\dt` 같은 psql 메타명령은 `-c` 안에서 `SET ...;` 같은 SQL과 섞어 쓰면 동작하지 않으므로 단독 실행한다.)

- [ ] **Step 2: DBeaver로 접속해 리포트용 스크린샷 캡처**

실행 방법 (DBeaver):
1. DBeaver 새 연결 생성: Host `localhost`, Port `5432`, Database `academic_db`, Username `iin-u`
2. 연결 성공 화면(좌측 트리에 `academic_db`가 연결된 상태로 표시)을 캡처 → `report/screenshots/q00_connect.png` 로 저장
3. SQL 편집기에서 아래 쿼리를 실행하고 결과 그리드를 캡처 → `report/screenshots/q00_ddl.png` 로 저장
```sql
SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'academic'
ORDER BY table_name;
```
Expected: course/department/enrollment/professor/student 5행이 그리드에 표시된 화면

- [ ] **Step 3: 커밋 없음 (스크린샷은 리포트 완성 시 Task 5에서 함께 커밋)**

---

### Task 2: 샘플 데이터 INSERT

**Files:**
- Create: `sql/insert.sql`

**Interfaces:**
- Consumes: Task 1의 테이블·컬럼·제약
- Produces: department 5 / professor 6 / student 12 / course 8 / enrollment 16 건. student의 `admission_date`는 FR7(신입생 집계) 시연을 위해 동일 연도·학과 중복 2건, 2학기(9월) 입학 2건을 포함한다. enrollment의 `grade`는 F(60미만) 1건을 포함해 이수학점 판별(FR8) 로직을 검증할 수 있게 한다.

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

-- 학생 (재학8/휴학2/졸업2, phone 3명 NULL)
-- FR7 시연: 2019년 dept1(컴퓨터공학) 입학이 2명 → 학과별 신입생수 집계에서 count=2 확인 가능
-- FR7 시연: 2020002(안중근), 2018002(나혜석)는 9월 입학 → 2학기 입학 판별 확인 가능
INSERT INTO student (student_no, student_name, dept_id, admission_date, birth_date, phone, status) VALUES
  ('2019001', '홍길동',   1, '2019-03-02', '2000-05-14', '010-1111-0001', '재학'),
  ('2019002', '김유신',   1, '2019-03-02', '2001-07-22', NULL,            '재학'),
  ('2020001', '신사임당', 2, '2020-03-02', '2002-01-30', '010-1111-0003', '재학'),
  ('2020002', '안중근',   2, '2020-09-01', '2001-12-25', '010-1111-0004', '휴학'),
  ('2021001', '강감찬',   3, '2021-03-02', '2003-03-03', NULL,            '재학'),
  ('2021002', '유관순',   4, '2021-03-02', '2004-08-19', '010-1111-0006', '재학'),
  ('2022001', '서재필',   5, '2022-03-02', '2002-09-09', NULL,            '재학'),
  ('2022002', '전형필',   1, '2022-03-02', '2003-10-10', '010-1111-0008', '재학'),
  ('2023001', '윤봉길',   3, '2023-03-02', '2000-02-29', '010-1111-0009', '휴학'),
  ('2018001', '이순신',   2, '2018-03-02', '1999-11-11', '010-1111-0010', '졸업'),
  ('2018002', '나혜석',   4, '2018-09-01', '1999-04-04', '010-1111-0011', '졸업'),
  ('2024001', '김구',     5, '2024-03-02', '2005-06-06', '010-1111-0012', '재학');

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

-- 수강신청 (grade 일부 NULL=수강중, 60미만 F 1건 포함, 9단계 등급 전 구간 분포)
INSERT INTO enrollment (student_id, course_id, enroll_date, grade) VALUES
  ( 1, 1, '2024-03-02', 95),   -- A+
  ( 1, 7, '2025-03-02', NULL), -- 수강중
  ( 2, 1, '2024-03-02', 88),   -- B+
  ( 2, 2, '2024-09-01', 76),   -- C0
  ( 8, 1, '2024-03-02', 55),   -- F (이수학점 미인정 검증용)
  ( 5, 3, '2024-03-02', 91),   -- A0
  ( 6, 5, '2024-09-01', NULL), -- 수강중
  ( 6, 4, '2024-03-02', 67),   -- D+
  ( 7, 5, '2024-09-01', 73),   -- C0
  ( 9, 5, '2024-09-01', 84),   -- B0
  ( 9, 6, '2025-03-02', NULL), -- 수강중
  ( 3, 7, '2025-03-02', 78),   -- C+
  (10, 7, '2025-03-02', 90),   -- A0
  ( 4, 8, '2024-09-01', 85),   -- B+
  (11, 8, '2024-09-01', 63),   -- D0
  (12, 4, '2024-03-02', 98);   -- A+
```

- [ ] **Step 2: 실행하여 건수 확인**

실행 방법 (터미널):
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

(이 확인은 스크린샷 없이 psql 터미널 출력만으로 검증한다. 리포트 §5는 Task 1의 `q00_connect.png`/`q00_ddl.png`만 사용하며, INSERT 건수 확인은 리포트에 별도로 넣지 않는다.)

- [ ] **Step 3: 커밋**

```bash
git add sql/insert.sql
git commit -m "feat: 학사 관리 샘플 데이터 INSERT 스크립트 추가"
```

---

### Task 3: 문항별 조회 쿼리 (Q1~Q12)

**Files:**
- Create: `sql/queries.sql`

**Interfaces:**
- Consumes: Task 1·2의 스키마와 데이터
- Produces: Q1~Q9(필수) + Q10~Q12(선택) 쿼리. Task 5(리포트)가 이 문항 번호·SQL을 그대로 인용한다.

- [ ] **Step 1: `sql/queries.sql` 작성**

```sql
-- ============================================================
-- queries.sql : 문항별 실습 쿼리 (실행: psql -d academic_db -f sql/queries.sql)
-- Q1~Q9 = design-prompt.md 필수 항목, Q10~Q12 = "(선택)" 가점 항목
-- 리포트에서는 각 문항의 SQL + 실행 결과 스크린샷을 한 쌍으로 넣는다.
-- ============================================================
SET search_path TO academic;

-- Q1) WHERE + ORDER BY : 재학생을 학과·학번 오름차순 조회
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

-- Q4) CASE WHEN : 성적 점수 → 9단계 등급 (Spec v2 §3.5 환산표, NULL=수강중)
SELECT e.enroll_id, s.student_name, c.course_name, e.grade,
       CASE WHEN e.grade IS NULL THEN '수강중'
            WHEN e.grade >= 95 THEN 'A+'
            WHEN e.grade >= 90 THEN 'A0'
            WHEN e.grade >= 85 THEN 'B+'
            WHEN e.grade >= 80 THEN 'B0'
            WHEN e.grade >= 75 THEN 'C+'
            WHEN e.grade >= 70 THEN 'C0'
            WHEN e.grade >= 65 THEN 'D+'
            WHEN e.grade >= 60 THEN 'D0'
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

-- Q7) 교차 테이블 JOIN : 학생·학과·과목·담당교수·성적 (4개 테이블)
SELECT s.student_name, d.dept_name, c.course_name,
       p.prof_name AS professor,
       COALESCE(e.grade::text, '미입력') AS grade
FROM enrollment e
JOIN student    s ON e.student_id = s.student_id
JOIN department d ON s.dept_id    = d.dept_id
JOIN course     c ON e.course_id  = c.course_id
JOIN professor  p ON c.prof_id    = p.prof_id
ORDER BY s.student_name, c.course_name;

-- Q8) 신입생 목록 + 학과별 신입생 수 집계 (필수, FR7)
-- 입학 학기 판별: 1~8월=1학기, 9~12월=2학기 (Global Constraints)
-- (8-1) 특정 연도(2019년) 신입생 목록 + 학기 표시
SELECT student_no, student_name, dept_id, admission_date,
       EXTRACT(YEAR FROM admission_date)::INT AS admission_year,
       CASE WHEN EXTRACT(MONTH FROM admission_date) <= 8 THEN 1 ELSE 2 END AS admission_semester
FROM student
WHERE EXTRACT(YEAR FROM admission_date) = 2019
ORDER BY dept_id, student_no;

-- (8-2) 학과별 신입생 수 집계 (연도별)
SELECT d.dept_name,
       EXTRACT(YEAR FROM s.admission_date)::INT AS admission_year,
       COUNT(*) AS freshman_count
FROM student s
JOIN department d ON s.dept_id = d.dept_id
GROUP BY d.dept_name, EXTRACT(YEAR FROM s.admission_date)
ORDER BY admission_year, d.dept_name;

-- Q9) 졸업요건 판별 (필수, FR8)
-- 이수학점 = grade IS NOT NULL AND grade >= 60 인 enrollment의 credit 합 (F는 이수 미인정)
-- 참고: 본 실습 데이터는 과목 카탈로그가 8개(최대 취득 가능 총학점 약 23점)로 축소되어 있어
--       130학점 기준을 실제로 충족하는 학생은 나타나지 않는다. 이는 정상이며,
--       CASE 로직 자체(충족/미충족 분기)가 올바르게 동작하는지가 검증 대상이다.
SELECT s.student_no, s.student_name,
       COALESCE(SUM(c.credit) FILTER (WHERE e.grade IS NOT NULL AND e.grade >= 60), 0) AS 이수학점,
       CASE WHEN COALESCE(SUM(c.credit) FILTER (WHERE e.grade IS NOT NULL AND e.grade >= 60), 0) >= 130
            THEN '졸업대상'
            ELSE '미충족' END AS 졸업요건
FROM student s
LEFT JOIN enrollment e ON s.student_id = e.student_id
LEFT JOIN course c ON e.course_id = c.course_id
GROUP BY s.student_id, s.student_no, s.student_name
ORDER BY 이수학점 DESC, s.student_no;

-- Q10) JOIN + 집계 (선택)
-- (10-1) 과목별 수강 인원
SELECT c.course_name, COUNT(e.enroll_id) AS enrolled_count
FROM course c
LEFT JOIN enrollment e ON c.course_id = e.course_id
GROUP BY c.course_name
ORDER BY enrolled_count DESC, c.course_name;

-- (10-2) 학과별 재학생 수
SELECT d.dept_name, COUNT(s.student_id) AS enrolled_students
FROM department d
LEFT JOIN student s ON d.dept_id = s.dept_id AND s.status = '재학'
GROUP BY d.dept_name
ORDER BY enrolled_students DESC, d.dept_name;

-- Q11) 과목별 정원·신청인원·여석·마감여부 (선택, JUMP풍)
SELECT c.course_name, c.capacity AS 정원,
       COUNT(e.enroll_id) AS 신청인원,
       c.capacity - COUNT(e.enroll_id) AS 여석,
       CASE WHEN c.capacity - COUNT(e.enroll_id) <= 0 THEN '마감'
            ELSE '신청가능' END AS 신청상태
FROM course c
LEFT JOIN enrollment e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name, c.capacity
ORDER BY 여석 ASC, c.course_name;

-- Q12) 학생별 학점 가중 평점 (GPA, 4.5 스케일, 선택, JUMP풍). 성적 입력된 과목만 반영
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

실행 방법 (터미널):
```bash
psql -d academic_db -f sql/queries.sql
```
Expected: Q1~Q12이 순서대로 실행되고 에러 없이 결과 테이블 출력. Q1 재학생 8행. Q3 12행 중 3행이 '연락처 미등록'. Q4 letter_grade에 '수강중' 3건, 'F' 1건 포함 9단계 등급 표시. Q8(8-1) 2019년 신입생 2행(dept1), Q8(8-2) 2019/컴퓨터공학 freshman_count=2. Q9 전 학생 '미충족'(§Q9 주석 참고), 이수학점 내림차순 정렬. Q11 자료구조·선형대수·알고리즘 '마감'. Q12 GPA 내림차순.

- [ ] **Step 3: DBeaver로 문항별 실행 + 스크린샷 캡처**

실행 방법 (DBeaver):
1. `sql/queries.sql`을 DBeaver SQL 편집기에서 열고, 문항 주석(`-- Q1)` 등) 단위로 블록을 선택해 개별 실행한다 (전체 실행 시 마지막 결과만 표시되므로 문항별로 나눠 실행)
2. 각 문항 실행 결과 그리드를 캡처해 `report/screenshots/q1.png` ~ `report/screenshots/q12.png`로 저장 (Q8, Q9, Q10, Q11, Q12는 하위 쿼리가 2개인 경우 각각 `q8a.png`/`q8b.png`, `q10a.png`/`q10b.png` 형식으로 저장)
Expected: Q1~Q12 각각 결과 그리드가 위 Step 2의 Expected와 일치하는 화면

- [ ] **Step 4: 커밋**

```bash
git add sql/queries.sql
git commit -m "feat: 문항별 실습 조회 쿼리(Q1~Q12) 추가"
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
// Note{} 블록(Sticky Note)은 dbdiagram.io 유료(Personal Pro) 플랜 전용이라
// 무료 플랜에서는 렌더링되지 않는다. 대신 "컬럼 타입 자리"에 설명을 직접 넣는다 —
// 컬럼명/타입은 항상 평문으로 표시되고 클릭·호버가 필요 없으므로 플랜과 무관하게 항상 보인다.
Table "범례_LEGEND" {
  "pk" "기본키(Primary Key)"
  "ref: >" "외래키(FK), 화살표가 참조 대상(1) 쪽을 향함"
  "1 ──< N" "카디널리티 표기: 1(학과) 대 N(학생/교수/과목)"
  "N:M 해소" "학생 × 과목 다대다 → enrollment 교차 테이블로 해소"
  "not null / unique" "필수 · 유일 제약"
  "PK 설계 원칙" "개인정보 무관 대리키(SERIAL). 학번(student_no)은 UNIQUE 일반 컬럼(PK 아님)"
}
```

- [ ] **Step 2: dbdiagram.io에서 렌더링 + 스크린샷 캡처**

실행 방법 (브라우저, dbdiagram.io):
1. dbdiagram.io 접속 → 새 다이어그램 → 위 DBML 전체를 붙여넣기
2. 테이블을 드래그해 관계선 겹침 제거: department를 중앙, professor/student를 좌우, course·enrollment를 우측 흐름으로 배치. LEGEND 박스는 빈 공간에 배치
3. 화면을 캡처하거나 Export → PNG로 저장 → `erd/academic.png` 저장 (리포트 §4에서 참조)
Expected: department→professor, department→student, professor→course, student→enrollment, course→enrollment 관계선이 겹치지 않게 표시되고 범례 박스가 포함된 이미지

- [ ] **Step 3: 커밋**

```bash
git add erd/academic.dbml
git commit -m "feat: dbdiagram.io용 ERD DBML + 범례 추가"
```

(참고: `erd/academic.png`는 브라우저 Export 산출물이라 git 추적 대상 여부는 사용자 판단에 맡긴다. 리포트에 삽입할 경우 `git add erd/academic.png`를 이 커밋 또는 Task 5 커밋에 포함한다.)

---

### Task 5: 리포트 갱신 (Spec v2 반영, Q1~Q12)

**Files:**
- Modify: `report/report.md` (기존 파일. FR7·FR8·CR8 요구사항 추가, 문항을 Q1~Q12로 재구성, 9단계 등급표 반영)

**Interfaces:**
- Consumes: Task 3의 문항 목록(Q1~Q12), Task 4의 ERD 이미지, Task 1의 접속 스크린샷

- [ ] **Step 1: 요구사항 정의 섹션(§2) 갱신**

`report/report.md`의 "2.1 기능 요구사항" 표에 아래 행 추가 (기존 FR1~FR6 유지, 기존 FR7·FR8은 아래처럼 번호·내용 정정 후 FR9·FR10으로 재배치):

```markdown
| FR7 | 학기/연도별 신입생 목록을 조회하고 학과별 신입생 수를 집계한다 |
| FR8 | 학생별 총 이수학점을 기준으로 졸업 요건 충족 여부를 판별한다 |
| FR9 | (선택) 과목별 정원 대비 수강 여석·마감 여부를 조회한다 |
| FR10 | (선택) 학생별 학점 가중 평점(GPA, 4.5 스케일)을 산출한다 |
```

"2.3 제약 요구사항" 표에 아래 행 추가:
```markdown
| CR8 | 과목 정원(capacity)은 1 이상이어야 한다 | CHECK (capacity > 0) |
```

"2.3" 다음에 "2.5 산정 기준" 섹션을 신설하고 Spec v2 §3.5 표(9단계 등급 환산표, 졸업 최소 이수학점 130, 이수학점 인정 기준, 입학 학기 판별 기준)를 그대로 옮겨 적는다.

- [ ] **Step 2: "6. 문항별 실습 결과" 섹션을 Q1~Q12로 교체**

기존 Q1~Q10 섹션을 Task 3의 `sql/queries.sql` 내용과 1:1로 맞춰 Q1~Q12로 교체한다. 각 문항 블록은 다음 형식을 유지한다:

```markdown
### Q8. 신입생 목록 + 학과별 집계 (신입생 집계, 필수)

```sql
(Task 3의 Q8 SQL 그대로)
```

〔📷 스크린샷: report/screenshots/q8a.png〕
〔📷 스크린샷: report/screenshots/q8b.png〕
```

Q4는 9단계 등급 CASE로, Q9는 졸업요건 판별 CASE로 교체하고, Q9 섹션 본문에 "본 실습 데이터는 과목이 8개로 축소되어 있어 130학점 기준을 실제로 충족하는 학생은 나타나지 않는다"는 안내 문장을 추가한다 (Task 3 Q9 주석과 동일 내용).

- [ ] **Step 3: 스크린샷 자리를 실제 이미지 링크로 교체**

Task 1·3·4에서 저장한 `report/screenshots/*.png`, `erd/academic.png` 파일을 사용해 `〔📷 스크린샷: ...〕` 자리를 Markdown 이미지 문법으로 교체한다:
```markdown
![Q1 실행 결과](screenshots/q1.png)
```

- [ ] **Step 4: PDF 변환 확인**

실행 방법:
1. VS Code "Markdown PDF" 확장 또는 브라우저 인쇄 기능으로 `report/report.md` → `report/report.pdf` 변환
2. 변환된 PDF를 열어 모든 이미지가 깨지지 않고 표시되는지, 문항 순서(Q1~Q12)가 맞는지 확인
Expected: 요구사항(FR1~FR10, CR1~CR8, 산정 기준)·ERD·접속결과·Q1~Q9(필수)·Q10~Q12(선택) 문항이 모두 포함된 PDF (문항마다 SQL + 결과 스크린샷 1:1)

- [ ] **Step 5: 커밋**

```bash
git add report/report.md report/screenshots erd/academic.png
git commit -m "docs: 리포트를 Spec v2 기준으로 갱신 (FR7·FR8, Q1~Q12)"
```

---

## 실행 후 남는 수작업 (사람이 직접)

1. DBeaver 연결 + `ddl→insert→queries` 실행하며 각 문항 결과 스크린샷 캡처 (Task 1·2·3)
2. dbdiagram.io에서 DBML 붙여넣기 → 관계선 정리 → `erd/academic.png` Export (Task 4)
3. `report/report.md`의 스크린샷 자리에 이미지 삽입 → PDF 변환 (Task 5)

## Self-Review 결과

- **Spec 커버리지**: Spec v2 §3(FR1~FR10, DR1~4, CR1~8, §3.5 산정기준) 모두 Task 2·3·5에서 다뤄짐. §8 스키마는 변경 없음이 Task 1에서 확인됨. §10 쿼리셋(Q1~Q12)이 Task 3·5에 1:1 반영됨. §11 제출물 워크플로우가 Task 1·4·5의 스크린샷 절차로 구현됨.
- **플레이스홀더 없음**: 모든 SQL·DBML 전체 포함, "TBD"·"추후 작성" 없음.
- **일관성**: Task 2의 학생/enrollment 데이터가 Task 3 Q8(신입생 집계)·Q9(졸업판별)·Q4(9단계 등급)의 기대 결과와 정확히 대응하도록 설계함 (2019년 dept1 신입생 2명, F등급 1건, 9월 입학 2건).
- **알려진 제약**: Q9(졸업요건)는 카탈로그 규모(과목 8개, 최대 취득 가능 23학점) 특성상 데모 데이터에서 130학점 기준을 충족하는 학생이 실제로 나타나지 않는다. Task 3 Step 1·2, Task 5 Step 2에 이 사실과 이유를 명시해 감점 요인이 되지 않도록 처리함.
