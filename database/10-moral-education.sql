-- Install the comprehensive assessment catalog without changing historical scores.
START TRANSACTION;
INSERT INTO moral_info(moral_id,moral_type,moral_sum,remark) VALUES
('M0002','Comprehensive Moral Assessment',100.00,'Ten equally weighted indicators');
INSERT INTO moral_indicator_info(moral_indicator_id,moral_id,moral_name,moral_type,max_score,remark) VALUES
('MI0003','M0002','Active Classroom Participation','Academic Conduct',10.00,NULL),
('MI0004','M0002','Active Response to Questions','Academic Conduct',10.00,NULL),
('MI0005','M0002','Homework Completion','Academic Conduct',10.00,NULL),
('MI0006','M0002','Appropriate Classroom Footwear','Personal Conduct',10.00,NULL),
('MI0007','M0002','Appropriate Classroom Attire','Personal Conduct',10.00,NULL),
('MI0008','M0002','Patriotism','Personal Conduct',10.00,NULL),
('MI0009','M0002','Respect for Teachers','Personal Conduct',10.00,NULL),
('MI0010','M0002','Unity and Friendliness','Personal Conduct',10.00,NULL),
('MI0011','M0002','Discipline and Law Compliance','Personal Conduct',10.00,NULL),
('MI0012','M0002','Diligence in Study','Academic Conduct',10.00,NULL);
COMMIT;
