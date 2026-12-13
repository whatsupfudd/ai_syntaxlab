BEGIN;
CREATE SCHEMA stxl;
SET LOCAL search_path=stxl,public;
CREATE TABLE schema_release (version integer PRIMARY KEY, installed_at timestamptz NOT NULL DEFAULT now());
INSERT INTO schema_release(version) VALUES (1);
CREATE TABLE language (code text PRIMARY KEY, label text NOT NULL);
CREATE TABLE language_profile (code text PRIMARY KEY, language_fk text NOT NULL REFERENCES language, label text NOT NULL, script text NOT NULL, direction text NOT NULL CHECK(direction IN ('ltr','rtl')), status text NOT NULL CHECK(status IN ('planned','experimental','qualified')));
CREATE TABLE capability (code text PRIMARY KEY, label text NOT NULL, description text NOT NULL);
CREATE TABLE language_capability (profile_fk text REFERENCES language_profile, capability_fk text REFERENCES capability, maturity smallint NOT NULL DEFAULT 0 CHECK(maturity BETWEEN 0 AND 5), PRIMARY KEY(profile_fk,capability_fk));
CREATE TABLE engine_release (uid bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY, engine text NOT NULL, release text NOT NULL, implementation_ref text NOT NULL, UNIQUE(engine,release));
CREATE TABLE application_profile (code text PRIMARY KEY,label text NOT NULL);
INSERT INTO language VALUES ('en','English'),('ar','Arabic'),('hi','Hindi'),('zh','Chinese');
INSERT INTO language_profile VALUES ('en','en','English','Latn','ltr','experimental'),('ar-MSA','ar','Modern Standard Arabic','Arab','rtl','planned'),('hi','hi','Hindi','Deva','ltr','planned'),('zh-Hans','zh','Mandarin (simplified script)','Hans','ltr','planned');
INSERT INTO capability VALUES
('LC-01','Text segmentation','Sentence and source boundaries'),('LC-02','Tokenisation','Tokens, punctuation and Unicode'),('LC-03','Morphology','Lemma and features'),('LC-04','Lexical ambiguity','Candidate lexical categories'),('LC-05','Basic predication','Predicate and arguments'),('LC-06','Agreement','Feature agreement'),('LC-07','Nominal structure','Noun phrase structures'),('LC-08','Modification','Modifier attachment'),('LC-09','Verb structure','Voice, tense, aspect and modality'),('LC-10','Coordination','Coordinated phrases and clauses'),('LC-11','Subordination','Embedded clauses'),('LC-12','Relative clauses','Relative dependencies'),('LC-13','Questions','Interrogative structures'),('LC-14','Gaps and extraction','Long-distance relations'),('LC-15','Logical operators','Negation and connectives'),('LC-16','Quantification','Quantifier representations'),('LC-17','Scope','Operator scope'),('LC-18','Reference','Anaphora and coreference'),('LC-19','Discourse','Attribution and discourse'),('LC-20','Knowledge expressions','Obligations and conditions'),('LC-21','Quantitative expressions','Numbers, units and dates'),('LC-22','Noncanonical language','Fragments and technical text'),('BOOT-01','Bootstrap word count','Whitespace-separated units; infrastructure only, not linguistic tokenisation');
INSERT INTO language_capability(profile_fk,capability_fk) SELECT p.code,c.code FROM language_profile p CROSS JOIN capability c;
INSERT INTO engine_release(engine,release,implementation_ref) VALUES ('bootstrap','1','SyntaxLab.Execution.Engine/whitespace-v1');
INSERT INTO application_profile VALUES ('venturepilot','VenturePilot'),('skillbridge','SkillBridge'),('ateventure','AteVenture');
COMMIT;
