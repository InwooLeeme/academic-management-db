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
