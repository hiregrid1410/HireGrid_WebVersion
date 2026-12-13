const { pool } = require("../config/database");
const env = require("../config/env");
const bcrypt = require("bcrypt");

const createTablesQuery = `
  -- 1. users
  CREATE TABLE IF NOT EXISTS users (
    id VARCHAR(255) PRIMARY KEY,
    email VARCHAR(255) UNIQUE NOT NULL,
    password VARCHAR(255),
    role VARCHAR(50) DEFAULT 'student',
    name VARCHAR(255),
    branch VARCHAR(255),
    semester VARCHAR(50),
    xp INTEGER DEFAULT 0,
    level INTEGER DEFAULT 1,
    rank VARCHAR(100) DEFAULT 'Rising Scholar',
    specialization VARCHAR(255),
    has_full_premium BOOLEAN DEFAULT FALSE,
    device_id VARCHAR(255),
    max_devices INTEGER DEFAULT 1,
    allowed_devices JSONB DEFAULT '[]',
    active_plan_id VARCHAR(255),
    plan_expiry BIGINT,
    google_id VARCHAR(255),
    auth_provider VARCHAR(50) DEFAULT 'local',
    profile_picture TEXT,
    module_scores JSONB DEFAULT '{}',
    purchased_companies JSONB DEFAULT '[]',
    granted_company_access JSONB DEFAULT '{}',
    granted_subject_access JSONB DEFAULT '{}',
    granted_topic_access JSONB DEFAULT '{}',
    granted_exam_access JSONB DEFAULT '{}',
    granted_module_access JSONB DEFAULT '{}',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
  );

  -- 2. admin_users
  CREATE TABLE IF NOT EXISTS admin_users (
    id VARCHAR(255) PRIMARY KEY,
    email VARCHAR(255) UNIQUE NOT NULL,
    password VARCHAR(255) NOT NULL,
    role VARCHAR(50) NOT NULL,
    name VARCHAR(255),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
  );

  -- 3. modules
  CREATE TABLE IF NOT EXISTS modules (
    id VARCHAR(255) PRIMARY KEY,
    title VARCHAR(255) NOT NULL,
    questions JSONB DEFAULT '[]',
    module_type VARCHAR(100) DEFAULT 'general',
    parent_id VARCHAR(255),
    description TEXT,
    category VARCHAR(255),
    time_limit INTEGER,
    pass_percentage INTEGER,
    marks_per_question NUMERIC(10,2),
    negative_marks NUMERIC(10,2),
    total_marks INTEGER,
    access_mode VARCHAR(100),
    access_type VARCHAR(100),
    is_premium BOOLEAN,
    price NUMERIC(10,2),
    display_order INTEGER,
    is_master BOOLEAN DEFAULT FALSE,
    sub_tests JSONB DEFAULT '[]',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
  );

  -- 6. companies
  CREATE TABLE IF NOT EXISTS companies (
    id VARCHAR(255) PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    description TEXT,
    logo_url TEXT,
    access_type VARCHAR(100) DEFAULT 'free',
    is_premium BOOLEAN DEFAULT FALSE,
    price NUMERIC(10, 2) DEFAULT 0,
    sell_type VARCHAR(100) DEFAULT 'pack',
    display_order INTEGER,
    created_at BIGINT
  );

  -- 7. exams
  CREATE TABLE IF NOT EXISTS exams (
    id VARCHAR(255) PRIMARY KEY,
    title VARCHAR(255) NOT NULL,
    description TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
  );

  -- 8. gate_branches
  CREATE TABLE IF NOT EXISTS gate_branches (
    id VARCHAR(255) PRIMARY KEY,
    name VARCHAR(255) NOT NULL
  );

  -- 9. gate_papers
  CREATE TABLE IF NOT EXISTS gate_papers (
    id VARCHAR(255) PRIMARY KEY,
    title VARCHAR(255) NOT NULL
  );

  -- 11. purchases
  CREATE TABLE IF NOT EXISTS purchases (
    id VARCHAR(255) PRIMARY KEY,
    user_id VARCHAR(255) NOT NULL,
    item_id VARCHAR(255) NOT NULL,
    item_type VARCHAR(100) NOT NULL,
    amount NUMERIC(10, 2) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
  );

  -- 12. settings
  CREATE TABLE IF NOT EXISTS settings (
    id VARCHAR(255) PRIMARY KEY,
    contact_number VARCHAR(100),
    whatsapp_number VARCHAR(100),
    upi_id VARCHAR(255),
    bank_details TEXT,
    instructions TEXT
  );

  -- 13. payment_requests
  CREATE TABLE IF NOT EXISTS payment_requests (
    id VARCHAR(255) PRIMARY KEY,
    user_id VARCHAR(255) NOT NULL,
    user_name VARCHAR(255),
    user_email VARCHAR(255),
    transaction_id VARCHAR(255),
    item_name VARCHAR(255),
    item_id VARCHAR(255),
    item_type VARCHAR(100) DEFAULT 'full_premium',
    amount NUMERIC(10, 2) DEFAULT 0,
    status VARCHAR(50) DEFAULT 'pending',
    duration INTEGER,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
  );

  -- 14. hierarchy_nodes
  CREATE TABLE IF NOT EXISTS hierarchy_nodes (
    id VARCHAR(255) PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    type VARCHAR(100) NOT NULL,
    parent_id VARCHAR(255),
    description TEXT,
    access_type VARCHAR(100) DEFAULT 'free',
    is_premium BOOLEAN DEFAULT FALSE,
    sell_type VARCHAR(100) DEFAULT 'pack',
    display_order INTEGER,
    created_at BIGINT
  );

  -- 16. plans
  CREATE TABLE IF NOT EXISTS plans (
    id VARCHAR(255) PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    price NUMERIC(10, 2) NOT NULL,
    duration_days INTEGER NOT NULL
  );

  -- 17. access_requests
  CREATE TABLE IF NOT EXISTS access_requests (
    id VARCHAR(255) PRIMARY KEY,
    user_id VARCHAR(255) NOT NULL,
    status VARCHAR(50) DEFAULT 'pending',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
  );

  -- 18. device_requests
  CREATE TABLE IF NOT EXISTS device_requests (
    id VARCHAR(255) PRIMARY KEY,
    user_id VARCHAR(255) NOT NULL,
    status VARCHAR(50) DEFAULT 'pending',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
  );

  -- 19. content_managers
  CREATE TABLE IF NOT EXISTS content_managers (
    id VARCHAR(255) PRIMARY KEY,
    email VARCHAR(255) UNIQUE NOT NULL,
    password VARCHAR(255) NOT NULL,
    role VARCHAR(50) DEFAULT 'content_manager',
    name VARCHAR(255),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
  );

  -- 20. otps
  CREATE TABLE IF NOT EXISTS otps (
    id VARCHAR(255) PRIMARY KEY,
    email VARCHAR(255) NOT NULL,
    otp VARCHAR(10) NOT NULL,
    expires_at TIMESTAMP NOT NULL,
    is_verified BOOLEAN DEFAULT FALSE,
    failed_attempts INTEGER DEFAULT 0,
    last_attempt_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
  );

  -- 20b. login_otps
  CREATE TABLE IF NOT EXISTS login_otps (
    id VARCHAR(255) PRIMARY KEY,
    user_id VARCHAR(255) NOT NULL,
    email VARCHAR(255) NOT NULL,
    otp_hash VARCHAR(255) NOT NULL,
    purpose VARCHAR(50) DEFAULT 'login',
    device_id VARCHAR(255),
    device_name VARCHAR(255),
    attempts INTEGER DEFAULT 0,
    max_attempts INTEGER DEFAULT 5,
    expires_at TIMESTAMP NOT NULL,
    used_at TIMESTAMP NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
  );

  -- 21. feedbacks
  CREATE TABLE IF NOT EXISTS feedbacks (
    id VARCHAR(255) PRIMARY KEY,
    user_id VARCHAR(255) NOT NULL,
    user_name VARCHAR(255),
    user_email VARCHAR(255),
    feedback_type VARCHAR(100),
    message TEXT NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
  );

  -- 22. questions
  CREATE TABLE IF NOT EXISTS questions (
    id VARCHAR(255) PRIMARY KEY,
    module_id VARCHAR(255) REFERENCES modules(id) ON DELETE CASCADE,
    question TEXT NOT NULL,
    options JSONB NOT NULL,
    correct_answer_index INTEGER,
    svg_code TEXT,
    display_order INTEGER,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
  );

  -- 23. first_attempts
  CREATE TABLE IF NOT EXISTS first_attempts (
    id VARCHAR(255) PRIMARY KEY,
    user_id VARCHAR(255) NOT NULL,
    user_name VARCHAR(255),
    user_email VARCHAR(255),
    student_branch VARCHAR(255),
    student_semester VARCHAR(50),
    module_id VARCHAR(255) NOT NULL,
    module_title VARCHAR(255),
    module_type VARCHAR(100),
    company_name VARCHAR(255),
    branch_name VARCHAR(255),
    score INTEGER NOT NULL,
    correct_count INTEGER NOT NULL,
    total_questions INTEGER NOT NULL,
    xp_earned INTEGER DEFAULT 0,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT unique_user_module_first_attempt UNIQUE (user_id, module_id)
  );
`;

async function initDb() {
  try {
    // Ensure all base tables exist with IF NOT EXISTS
    await pool.query(createTablesQuery);

    try {
      await pool.query(`
        ALTER TABLE users ADD COLUMN IF NOT EXISTS module_scores JSONB DEFAULT '{}';
        ALTER TABLE users ADD COLUMN IF NOT EXISTS purchased_companies JSONB DEFAULT '[]';
        ALTER TABLE users ADD COLUMN IF NOT EXISTS granted_company_access JSONB DEFAULT '{}';
        ALTER TABLE users ADD COLUMN IF NOT EXISTS granted_subject_access JSONB DEFAULT '{}';
        ALTER TABLE users ADD COLUMN IF NOT EXISTS granted_topic_access JSONB DEFAULT '{}';
        ALTER TABLE users ADD COLUMN IF NOT EXISTS granted_exam_access JSONB DEFAULT '{}';
        ALTER TABLE users ADD COLUMN IF NOT EXISTS granted_module_access JSONB DEFAULT '{}';
        ALTER TABLE users ADD COLUMN IF NOT EXISTS max_devices INTEGER DEFAULT 1;
        ALTER TABLE users ADD COLUMN IF NOT EXISTS allowed_devices JSONB DEFAULT '[]';
        
        ALTER TABLE plans ADD COLUMN IF NOT EXISTS upi_id VARCHAR(255);
        ALTER TABLE plans ADD COLUMN IF NOT EXISTS contact_number VARCHAR(255);
        
        ALTER TABLE settings ADD COLUMN IF NOT EXISTS qr_code TEXT;
        ALTER TABLE settings ADD COLUMN IF NOT EXISTS payment_number VARCHAR(255);
        
        ALTER TABLE plans ADD COLUMN IF NOT EXISTS qr_code TEXT;
        ALTER TABLE plans ADD COLUMN IF NOT EXISTS payment_number VARCHAR(255);
        ALTER TABLE plans ADD COLUMN IF NOT EXISTS active_from BIGINT;
        ALTER TABLE plans ADD COLUMN IF NOT EXISTS active_until BIGINT;

        CREATE TABLE IF NOT EXISTS exam_attempts (
          id VARCHAR(255) PRIMARY KEY,
          user_id VARCHAR(255) NOT NULL,
          module_id VARCHAR(255) NOT NULL,
          started_at BIGINT NOT NULL,
          expires_at BIGINT NOT NULL,
          status VARCHAR(50) DEFAULT 'active',
          violation_count INTEGER DEFAULT 0,
          last_activity BIGINT NOT NULL,
          answers JSONB DEFAULT '{}',
          created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        );

        CREATE TABLE IF NOT EXISTS security_logs (
          id VARCHAR(255) PRIMARY KEY,
          user_id VARCHAR(255),
          user_name VARCHAR(255),
          user_email VARCHAR(255),
          event_type VARCHAR(100) NOT NULL,
          details TEXT,
          created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        );

        CREATE INDEX IF NOT EXISTS idx_exam_attempts_user_module ON exam_attempts(user_id, module_id);
        CREATE INDEX IF NOT EXISTS idx_purchases_user_id ON purchases(user_id);
        CREATE INDEX IF NOT EXISTS idx_first_attempts_user_module ON first_attempts(user_id, module_id);
        CREATE INDEX IF NOT EXISTS idx_security_logs_created_at ON security_logs(created_at DESC);
      `);
    } catch (migErr) {
      console.error("Critical bootstrap schema migration failed:", migErr.message);
    }

    await pool.query(`
      CREATE TABLE IF NOT EXISTS schema_migrations (
        version VARCHAR(255) PRIMARY KEY,
        run_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
      );
    `);

    const migrationCheck = await pool.query(`SELECT 1 FROM schema_migrations WHERE version = 'v1'`);
    if (!migrationCheck.rows.length) {
      console.log("Running schema alterations (v1)...");
      await pool.query(`
        DROP TABLE IF EXISTS scores, gate_scores, notifications, audit_logs CASCADE;

        CREATE TABLE IF NOT EXISTS first_attempts (
          id VARCHAR(255) PRIMARY KEY,
          user_id VARCHAR(255) NOT NULL,
          user_name VARCHAR(255),
          user_email VARCHAR(255),
          student_branch VARCHAR(255),
          student_semester VARCHAR(50),
          module_id VARCHAR(255) NOT NULL,
          module_title VARCHAR(255),
          module_type VARCHAR(100),
          company_name VARCHAR(255),
          branch_name VARCHAR(255),
          score INTEGER NOT NULL,
          correct_count INTEGER NOT NULL,
          total_questions INTEGER NOT NULL,
          xp_earned INTEGER DEFAULT 0,
          created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
          CONSTRAINT unique_user_module_first_attempt UNIQUE (user_id, module_id)
        );

        CREATE TABLE IF NOT EXISTS plan_mappings (
          id VARCHAR(255) PRIMARY KEY,
          plan_id VARCHAR(255) REFERENCES plans(id) ON DELETE CASCADE,
          company_id VARCHAR(255) REFERENCES companies(id) ON DELETE CASCADE,
          branch_id VARCHAR(255) REFERENCES hierarchy_nodes(id) ON DELETE CASCADE,
          created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        );

        CREATE INDEX IF NOT EXISTS idx_plan_mappings_plan_id ON plan_mappings(plan_id);
        CREATE INDEX IF NOT EXISTS idx_plan_mappings_company_id ON plan_mappings(company_id);
        CREATE INDEX IF NOT EXISTS idx_plan_mappings_branch_id ON plan_mappings(branch_id);

        CREATE UNIQUE INDEX IF NOT EXISTS idx_users_email ON users(email);
        CREATE UNIQUE INDEX IF NOT EXISTS idx_admin_users_email ON admin_users(email);
        ALTER TABLE plans ADD COLUMN IF NOT EXISTS is_active BOOLEAN DEFAULT TRUE;
        ALTER TABLE plans ADD COLUMN IF NOT EXISTS is_freemium BOOLEAN DEFAULT FALSE;
        ALTER TABLE plans ADD COLUMN IF NOT EXISTS duration VARCHAR(50) DEFAULT 'free';
        ALTER TABLE plans ADD COLUMN IF NOT EXISTS learning_content JSONB DEFAULT '[]';
        ALTER TABLE plans ADD COLUMN IF NOT EXISTS company_modules JSONB DEFAULT '[]';
        ALTER TABLE plans ADD COLUMN IF NOT EXISTS free_demo_modules JSONB DEFAULT '[]';
        ALTER TABLE plans ADD COLUMN IF NOT EXISTS created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP;
        ALTER TABLE plans ALTER COLUMN duration_days DROP NOT NULL;

        CREATE INDEX IF NOT EXISTS idx_questions_module_id ON questions(module_id);
        CREATE INDEX IF NOT EXISTS idx_modules_module_type ON modules(module_type);
        CREATE INDEX IF NOT EXISTS idx_modules_parent_id ON modules(parent_id);
        CREATE INDEX IF NOT EXISTS idx_modules_type_parent ON modules(module_type, parent_id);
        CREATE INDEX IF NOT EXISTS idx_modules_display_order ON modules(display_order);
        CREATE INDEX IF NOT EXISTS idx_questions_module_order ON questions(module_id, display_order);
        CREATE INDEX IF NOT EXISTS idx_companies_display_order ON companies(display_order);
        CREATE INDEX IF NOT EXISTS idx_hierarchy_nodes_parent_type ON hierarchy_nodes(parent_id, type);
        CREATE INDEX IF NOT EXISTS idx_hierarchy_nodes_parent_id ON hierarchy_nodes(parent_id);
        CREATE INDEX IF NOT EXISTS idx_hierarchy_nodes_type ON hierarchy_nodes(type);
        CREATE INDEX IF NOT EXISTS idx_users_role ON users(role);
        CREATE INDEX IF NOT EXISTS idx_plans_is_active ON plans(is_active);

        ALTER TABLE questions ADD COLUMN IF NOT EXISTS positive_marks_override NUMERIC(10,2);
        ALTER TABLE payment_requests ADD COLUMN IF NOT EXISTS item_type VARCHAR(100) DEFAULT 'full_premium';
        ALTER TABLE payment_requests ADD COLUMN IF NOT EXISTS item_id VARCHAR(255);
        ALTER TABLE payment_requests ADD COLUMN IF NOT EXISTS duration INTEGER DEFAULT 12;
        ALTER TABLE users ADD COLUMN IF NOT EXISTS google_id VARCHAR(255);
        ALTER TABLE users ADD COLUMN IF NOT EXISTS auth_provider VARCHAR(50) DEFAULT 'local';
        ALTER TABLE users ADD COLUMN IF NOT EXISTS profile_picture TEXT;
        ALTER TABLE users ADD COLUMN IF NOT EXISTS email_verified BOOLEAN DEFAULT FALSE;
        ALTER TABLE users ADD COLUMN IF NOT EXISTS verified_at TIMESTAMP NULL;
        
        ALTER TABLE companies ADD COLUMN IF NOT EXISTS created_by VARCHAR(255);
        ALTER TABLE modules ADD COLUMN IF NOT EXISTS created_by VARCHAR(255);
        ALTER TABLE hierarchy_nodes ADD COLUMN IF NOT EXISTS created_by VARCHAR(255);
        
        ALTER TABLE modules ADD COLUMN IF NOT EXISTS description TEXT;
        ALTER TABLE modules ADD COLUMN IF NOT EXISTS category VARCHAR(255);
        ALTER TABLE modules ADD COLUMN IF NOT EXISTS time_limit INTEGER;
        ALTER TABLE modules ADD COLUMN IF NOT EXISTS pass_percentage INTEGER;
        ALTER TABLE modules ADD COLUMN IF NOT EXISTS marks_per_question NUMERIC(10,2);
        ALTER TABLE modules ADD COLUMN IF NOT EXISTS negative_marks NUMERIC(10,2);
        ALTER TABLE modules ADD COLUMN IF NOT EXISTS total_marks INTEGER;
        ALTER TABLE modules ADD COLUMN IF NOT EXISTS access_mode VARCHAR(100);
        ALTER TABLE modules ADD COLUMN IF NOT EXISTS access_type VARCHAR(100);
        ALTER TABLE modules ADD COLUMN IF NOT EXISTS is_premium BOOLEAN;
        ALTER TABLE modules ADD COLUMN IF NOT EXISTS price NUMERIC(10,2);
        ALTER TABLE modules ADD COLUMN IF NOT EXISTS display_order INTEGER;
        ALTER TABLE modules ADD COLUMN IF NOT EXISTS is_master BOOLEAN DEFAULT FALSE;
        ALTER TABLE modules ADD COLUMN IF NOT EXISTS sub_tests JSONB DEFAULT '[]';
        ALTER TABLE modules ADD COLUMN IF NOT EXISTS branch_id VARCHAR(255);
        CREATE INDEX IF NOT EXISTS idx_modules_branch_id ON modules(branch_id);

        ALTER TABLE hierarchy_nodes ADD COLUMN IF NOT EXISTS name VARCHAR(255);
        ALTER TABLE hierarchy_nodes ADD COLUMN IF NOT EXISTS description TEXT;
        ALTER TABLE hierarchy_nodes ADD COLUMN IF NOT EXISTS access_type VARCHAR(100) DEFAULT 'free';
        ALTER TABLE hierarchy_nodes ADD COLUMN IF NOT EXISTS is_premium BOOLEAN DEFAULT FALSE;
        ALTER TABLE hierarchy_nodes ADD COLUMN IF NOT EXISTS sell_type VARCHAR(100) DEFAULT 'pack';
        ALTER TABLE hierarchy_nodes ADD COLUMN IF NOT EXISTS display_order INTEGER;
        ALTER TABLE hierarchy_nodes ADD COLUMN IF NOT EXISTS created_at BIGINT;

        ALTER TABLE companies ADD COLUMN IF NOT EXISTS logo_url TEXT;
        ALTER TABLE companies ADD COLUMN IF NOT EXISTS access_type VARCHAR(100) DEFAULT 'free';
        ALTER TABLE companies ADD COLUMN IF NOT EXISTS is_premium BOOLEAN DEFAULT FALSE;
        ALTER TABLE companies ADD COLUMN IF NOT EXISTS price NUMERIC(10, 2) DEFAULT 0;
        ALTER TABLE companies ADD COLUMN IF NOT EXISTS sell_type VARCHAR(100) DEFAULT 'pack';
        ALTER TABLE companies ADD COLUMN IF NOT EXISTS display_order INTEGER;
        ALTER TABLE companies ADD COLUMN IF NOT EXISTS created_at BIGINT;

        ALTER TABLE users ADD COLUMN IF NOT EXISTS module_scores JSONB DEFAULT '{}';
        ALTER TABLE users ADD COLUMN IF NOT EXISTS purchased_companies JSONB DEFAULT '[]';
        ALTER TABLE users ADD COLUMN IF NOT EXISTS granted_company_access JSONB DEFAULT '{}';
        ALTER TABLE users ADD COLUMN IF NOT EXISTS granted_subject_access JSONB DEFAULT '{}';
        ALTER TABLE users ADD COLUMN IF NOT EXISTS granted_topic_access JSONB DEFAULT '{}';
        ALTER TABLE users ADD COLUMN IF NOT EXISTS granted_exam_access JSONB DEFAULT '{}';
        ALTER TABLE users ADD COLUMN IF NOT EXISTS granted_module_access JSONB DEFAULT '{}';
        ALTER TABLE users ADD COLUMN IF NOT EXISTS max_devices INTEGER DEFAULT 1;
        ALTER TABLE users ADD COLUMN IF NOT EXISTS allowed_devices JSONB DEFAULT '[]';

        ALTER TABLE device_requests ADD COLUMN IF NOT EXISTS user_name VARCHAR(255);
        ALTER TABLE device_requests ADD COLUMN IF NOT EXISTS user_email VARCHAR(255);
        ALTER TABLE device_requests ADD COLUMN IF NOT EXISTS device_id VARCHAR(255);
        ALTER TABLE device_requests ADD COLUMN IF NOT EXISTS device_name VARCHAR(255);

        ALTER TABLE payment_requests ADD COLUMN IF NOT EXISTS user_email VARCHAR(255);
        ALTER TABLE payment_requests ADD COLUMN IF NOT EXISTS transaction_id VARCHAR(255);
        ALTER TABLE payment_requests ADD COLUMN IF NOT EXISTS item_name VARCHAR(255);
        ALTER TABLE payment_requests ADD COLUMN IF NOT EXISTS amount NUMERIC(10, 2) DEFAULT 0;
        ALTER TABLE payment_requests ALTER COLUMN amount DROP NOT NULL;

        ALTER TABLE plans ADD COLUMN IF NOT EXISTS upi_id VARCHAR(255);
        ALTER TABLE plans ADD COLUMN IF NOT EXISTS contact_number VARCHAR(255);
        ALTER TABLE plans ADD COLUMN IF NOT EXISTS active_from BIGINT;
        ALTER TABLE plans ADD COLUMN IF NOT EXISTS active_until BIGINT;

        ALTER TABLE users ADD COLUMN IF NOT EXISTS theme VARCHAR(50) DEFAULT 'dark';
      `);

      const seedEmail = env.ADMIN_EMAIL;
      const seedPassword = env.ADMIN_PASSWORD;
      const seedName = env.ADMIN_NAME || "Admin";
      if (seedEmail && seedPassword) {
        const adminCheck = await pool.query(`SELECT id FROM admin_users WHERE email = $1`, [seedEmail]);
        if (adminCheck.rows.length === 0) {
          const hashedPassword = await bcrypt.hash(seedPassword, 10);
          const adminId = "super_admin_" + seedName.toLowerCase().replace(/\s+/g, "_");
          await pool.query(
            `INSERT INTO admin_users (id, email, password, name, role) VALUES ($1, $2, $3, $4, $5)`,
            [adminId, seedEmail, hashedPassword, seedName, "admin"]
          );
          console.log(`Super admin user ${seedName} seeded successfully.`);
        }
      }

      await pool.query(`INSERT INTO schema_migrations (version) VALUES ('v1') ON CONFLICT DO NOTHING`);
    }

    // --- Placement Mission V2 Migrations ---
    const migrationCheckV2 = await pool.query(`SELECT 1 FROM schema_migrations WHERE version = 'v2'`);
    if (migrationCheckV2.rows.length === 0) {
      try {
        await pool.query(`
          CREATE TABLE IF NOT EXISTS placement_mission_cycles (
            id VARCHAR(255) PRIMARY KEY,
            name VARCHAR(255) NOT NULL,
            is_active BOOLEAN DEFAULT TRUE,
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
          );

          ALTER TABLE modules ADD COLUMN IF NOT EXISTS is_placement_mission BOOLEAN DEFAULT FALSE;
          ALTER TABLE modules ADD COLUMN IF NOT EXISTS cycle_id VARCHAR(255) REFERENCES placement_mission_cycles(id) ON DELETE SET NULL;
          ALTER TABLE modules ADD COLUMN IF NOT EXISTS start_time BIGINT;
          ALTER TABLE modules ADD COLUMN IF NOT EXISTS end_time BIGINT;

          CREATE TABLE IF NOT EXISTS placement_mission_attempts (
            id VARCHAR(255) PRIMARY KEY,
            user_id VARCHAR(255) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
            module_id VARCHAR(255) NOT NULL REFERENCES modules(id) ON DELETE CASCADE,
            cycle_id VARCHAR(255) NOT NULL REFERENCES placement_mission_cycles(id) ON DELETE CASCADE,
            started_at BIGINT NOT NULL,
            expires_at BIGINT NOT NULL,
            submitted_at BIGINT,
            status VARCHAR(50) DEFAULT 'active',
            answers JSONB DEFAULT '{}',
            score NUMERIC(5,2),
            accuracy NUMERIC(5,2),
            completion_time INTEGER,
            xp_earned INTEGER DEFAULT 0,
            speed_bonus INTEGER DEFAULT 0,
            is_valid BOOLEAN DEFAULT TRUE,
            invalidated_by VARCHAR(255),
            invalidated_at TIMESTAMP,
            invalidated_reason TEXT,
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            CONSTRAINT unique_user_module_cycle UNIQUE (user_id, module_id, cycle_id)
          );

          CREATE INDEX IF NOT EXISTS idx_p_mission_attempts_user_id ON placement_mission_attempts(user_id);
          CREATE INDEX IF NOT EXISTS idx_p_mission_attempts_module_id ON placement_mission_attempts(module_id);
          CREATE INDEX IF NOT EXISTS idx_p_mission_attempts_cycle_id ON placement_mission_attempts(cycle_id);

          CREATE TABLE IF NOT EXISTS leaderboard_snapshots (
            id VARCHAR(255) PRIMARY KEY,
            cycle_id VARCHAR(255) REFERENCES placement_mission_cycles(id) ON DELETE CASCADE,
            rank INTEGER NOT NULL,
            user_id VARCHAR(255) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
            user_name VARCHAR(255),
            xp INTEGER NOT NULL,
            accuracy NUMERIC(5,2) NOT NULL,
            completion_time INTEGER NOT NULL,
            badge VARCHAR(100) NOT NULL,
            calculated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
          );

          CREATE INDEX IF NOT EXISTS idx_leaderboard_snapshots_cycle_id ON leaderboard_snapshots(cycle_id);

          CREATE TABLE IF NOT EXISTS leaderboard_job_runs (
            run_date DATE PRIMARY KEY,
            executed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            status VARCHAR(50) DEFAULT 'success',
            logs TEXT
          );
        `);

        const cycleCheck = await pool.query(`SELECT id FROM placement_mission_cycles LIMIT 1`);
        if (cycleCheck.rows.length === 0) {
          await pool.query(`
            INSERT INTO placement_mission_cycles (id, name, is_active)
            VALUES ('cycle_1', 'Cycle 1', TRUE)
          `);
        }

        await pool.query(`INSERT INTO schema_migrations (version) VALUES ('v2') ON CONFLICT DO NOTHING`);
      } catch (errV2) {
        console.error("Failed to run Placement Mission migration v2:", errV2.message);
      }
    }

    // --- Draft / Publish v3 Migrations ---
    const migrationCheckV3 = await pool.query(`SELECT 1 FROM schema_migrations WHERE version = 'v3'`);
    if (migrationCheckV3.rows.length === 0) {
      try {
        await pool.query(`
          ALTER TABLE modules ADD COLUMN IF NOT EXISTS publication_status VARCHAR(50) DEFAULT 'PUBLISHED';
          ALTER TABLE modules ADD COLUMN IF NOT EXISTS is_active BOOLEAN DEFAULT TRUE;
          ALTER TABLE companies ADD COLUMN IF NOT EXISTS publication_status VARCHAR(50) DEFAULT 'PUBLISHED';
          ALTER TABLE exams ADD COLUMN IF NOT EXISTS publication_status VARCHAR(50) DEFAULT 'PUBLISHED';
          ALTER TABLE hierarchy_nodes ADD COLUMN IF NOT EXISTS publication_status VARCHAR(50) DEFAULT 'PUBLISHED';

          CREATE INDEX IF NOT EXISTS idx_modules_pub_status ON modules(publication_status);
          CREATE INDEX IF NOT EXISTS idx_modules_time_range ON modules(start_time, end_time);
          CREATE INDEX IF NOT EXISTS idx_companies_pub_status ON companies(publication_status);
          CREATE INDEX IF NOT EXISTS idx_exams_pub_status ON exams(publication_status);
          CREATE INDEX IF NOT EXISTS idx_hierarchy_nodes_pub_status ON hierarchy_nodes(publication_status);
        `);
        await pool.query(`INSERT INTO schema_migrations (version) VALUES ('v3') ON CONFLICT DO NOTHING`);
      } catch (errV3) {
        console.error("Failed to run Draft/Publish migration v3:", errV3.message);
      }
    }

    // --- Performance Indexes v4 Migrations ---
    const migrationCheckV4 = await pool.query(`SELECT 1 FROM schema_migrations WHERE version = 'v4'`);
    if (migrationCheckV4.rows.length === 0) {
      try {
        await pool.query(`
          CREATE INDEX IF NOT EXISTS idx_modules_placement_cycle ON modules(is_placement_mission, is_active, cycle_id);
          CREATE INDEX IF NOT EXISTS idx_p_mission_attempts_user_cycle ON placement_mission_attempts(user_id, cycle_id);
          CREATE INDEX IF NOT EXISTS idx_p_mission_attempts_cycle_status_valid ON placement_mission_attempts(cycle_id, status, is_valid);
        `);
        await pool.query(`INSERT INTO schema_migrations (version) VALUES ('v4') ON CONFLICT DO NOTHING`);
      } catch (errV4) {
        console.error("Failed to run Performance Indexes migration v4:", errV4.message);
      }
    }

    // --- Production Scale Up v5 Migrations ---
    const migrationCheckV5 = await pool.query(`SELECT 1 FROM schema_migrations WHERE version = 'v5'`);
    if (migrationCheckV5.rows.length === 0) {
      try {
        await pool.query(`
          ALTER TABLE questions ADD COLUMN IF NOT EXISTS explanation TEXT;
          ALTER TABLE questions ADD COLUMN IF NOT EXISTS difficulty VARCHAR(50) DEFAULT 'medium';
          ALTER TABLE questions ADD COLUMN IF NOT EXISTS status VARCHAR(50) DEFAULT 'published';
          ALTER TABLE questions ADD COLUMN IF NOT EXISTS created_by VARCHAR(255);
          ALTER TABLE questions ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP;
          ALTER TABLE questions ADD COLUMN IF NOT EXISTS image_key TEXT;
          ALTER TABLE questions ADD COLUMN IF NOT EXISTS explanation_image_key TEXT;

          CREATE TABLE IF NOT EXISTS exam_questions (
            exam_id VARCHAR(255) NOT NULL,
            question_id VARCHAR(255) REFERENCES questions(id) ON DELETE CASCADE,
            question_order INTEGER,
            marks NUMERIC(10,2),
            negative_marks NUMERIC(10,2),
            PRIMARY KEY (exam_id, question_id)
          );

          CREATE INDEX IF NOT EXISTS idx_modules_parent_pub ON modules(parent_id, publication_status);
          CREATE INDEX IF NOT EXISTS idx_modules_type_pub ON modules(module_type, publication_status);
          CREATE INDEX IF NOT EXISTS idx_hierarchy_nodes_parent_type_pub ON hierarchy_nodes(parent_id, type, publication_status);
          CREATE INDEX IF NOT EXISTS idx_leaderboard_snapshots_cycle_rank ON leaderboard_snapshots(cycle_id, rank ASC);
          CREATE INDEX IF NOT EXISTS idx_questions_status ON questions(status);
          CREATE INDEX IF NOT EXISTS idx_exam_questions_exam_id ON exam_questions(exam_id);
        `);
        await pool.query(`INSERT INTO schema_migrations (version) VALUES ('v5') ON CONFLICT DO NOTHING`);
      } catch (errV5) {
        console.error("Failed to run Scale Up migration v5:", errV5.message);
      }
    }

    // --- Branch-Based Access System v6 Migrations ---
    const migrationCheckV6 = await pool.query(`SELECT 1 FROM schema_migrations WHERE version = 'v6'`);
    if (migrationCheckV6.rows.length === 0) {
      try {
        await pool.query(`
          CREATE TABLE IF NOT EXISTS branches (
            id VARCHAR(255) PRIMARY KEY,
            name VARCHAR(255) UNIQUE NOT NULL,
            code VARCHAR(50) UNIQUE NOT NULL,
            description TEXT,
            status VARCHAR(50) DEFAULT 'ACTIVE',
            is_general BOOLEAN DEFAULT FALSE,
            created_by VARCHAR(255),
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
          );

          CREATE UNIQUE INDEX IF NOT EXISTS idx_branches_unique_general ON branches (is_general) WHERE (is_general = TRUE);

          CREATE TABLE IF NOT EXISTS company_branch_mappings (
            id VARCHAR(255) PRIMARY KEY,
            company_id VARCHAR(255) REFERENCES companies(id) ON DELETE CASCADE,
            branch_id VARCHAR(255) REFERENCES branches(id) ON DELETE CASCADE,
            assignment_scope VARCHAR(50) DEFAULT 'SPECIFIC',
            created_by VARCHAR(255),
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
          );

          CREATE UNIQUE INDEX IF NOT EXISTS idx_company_branch_all ON company_branch_mappings (company_id) WHERE (assignment_scope = 'ALL');
          CREATE UNIQUE INDEX IF NOT EXISTS idx_company_branch_specific ON company_branch_mappings (company_id, branch_id) WHERE (assignment_scope = 'SPECIFIC');

          CREATE TABLE IF NOT EXISTS content_branch_mappings (
            id VARCHAR(255) PRIMARY KEY,
            content_id VARCHAR(255) NOT NULL,
            content_type VARCHAR(100) NOT NULL,
            branch_id VARCHAR(255) REFERENCES branches(id) ON DELETE CASCADE,
            assignment_scope VARCHAR(50) DEFAULT 'SPECIFIC',
            created_by VARCHAR(255),
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
          );

          CREATE UNIQUE INDEX IF NOT EXISTS idx_content_branch_all ON content_branch_mappings (content_id, content_type) WHERE (assignment_scope = 'ALL');
          CREATE UNIQUE INDEX IF NOT EXISTS idx_content_branch_specific ON content_branch_mappings (content_id, content_type, branch_id) WHERE (assignment_scope = 'SPECIFIC');

          ALTER TABLE users ADD COLUMN IF NOT EXISTS branch_id VARCHAR(255) REFERENCES branches(id) ON DELETE SET NULL;

          CREATE INDEX IF NOT EXISTS idx_users_branch_id ON users(branch_id);
          CREATE INDEX IF NOT EXISTS idx_cbm_company_id ON company_branch_mappings(company_id);
          CREATE INDEX IF NOT EXISTS idx_cbm_branch_id ON company_branch_mappings(branch_id);
          CREATE INDEX IF NOT EXISTS idx_cobm_content ON content_branch_mappings(content_id, content_type);
        `);

        const generalBranchCheck = await pool.query("SELECT id FROM branches WHERE is_general = TRUE LIMIT 1");
        let generalBranchId = "branch_general";
        if (generalBranchCheck.rows.length === 0) {
          await pool.query(`
            INSERT INTO branches (id, name, code, status, is_general, description, created_by)
            VALUES ($1, 'General', 'GENERAL', 'ACTIVE', TRUE, 'Default branch for general aptitude and safe system fallback.', 'system')
            ON CONFLICT DO NOTHING
          `, [generalBranchId]);
        }

        await pool.query(`
          INSERT INTO company_branch_mappings (id, company_id, branch_id, assignment_scope, created_by)
          SELECT 'cbm_all_' || id, id, NULL, 'ALL', 'system'
          FROM companies
          ON CONFLICT (company_id) WHERE (assignment_scope = 'ALL') DO NOTHING
        `);

        await pool.query(`
          INSERT INTO content_branch_mappings (id, content_id, content_type, branch_id, assignment_scope, created_by)
          SELECT 'cobm_all_mod_' || id, id, 'module', NULL, 'ALL', 'system'
          FROM modules
          ON CONFLICT (content_id, content_type) WHERE (assignment_scope = 'ALL') DO NOTHING
        `);

        await pool.query(`
          INSERT INTO content_branch_mappings (id, content_id, content_type, branch_id, assignment_scope, created_by)
          SELECT 'cobm_all_hn_' || id, id, 'hierarchy_node', NULL, 'ALL', 'system'
          FROM hierarchy_nodes
          ON CONFLICT (content_id, content_type) WHERE (assignment_scope = 'ALL') DO NOTHING
        `);

        await pool.query(`INSERT INTO schema_migrations (version) VALUES ('v6') ON CONFLICT DO NOTHING`);
      } catch (errV6) {
        console.error("Failed to run Branch-Based Access System migration v6:", errV6.message);
      }
    }

    // --- Module Revision (Spaced Repetition) v7 Migrations ---
    const migrationCheckV7 = await pool.query(`SELECT 1 FROM schema_migrations WHERE version = 'v7'`);
    if (migrationCheckV7.rows.length === 0) {
      console.log("Running Module Revision (Spaced Repetition) schema migrations (v7)...");
      try {
        await pool.query(`
          CREATE TABLE IF NOT EXISTS revision_modules (
            id VARCHAR(64) PRIMARY KEY,
            branch_id VARCHAR(64),
            subject_id VARCHAR(64),
            topic_id VARCHAR(64),
            title VARCHAR(255) NOT NULL,
            source_topic_id VARCHAR(64),
            source_module_ids JSONB DEFAULT '[]'::jsonb,
            mcq_count INT DEFAULT 50,
            selection_mode VARCHAR(32) DEFAULT 'random',
            is_active BOOLEAN DEFAULT true,
            created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
            updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
          );

          CREATE TABLE IF NOT EXISTS user_revision_schedules (
            id VARCHAR(64) PRIMARY KEY,
            user_id VARCHAR(64) NOT NULL,
            topic_id VARCHAR(64) NOT NULL,
            module_id VARCHAR(64),
            completed_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
            day1_due_at TIMESTAMP WITH TIME ZONE NOT NULL,
            day1_status VARCHAR(32) DEFAULT 'pending',
            day3_due_at TIMESTAMP WITH TIME ZONE NOT NULL,
            day3_status VARCHAR(32) DEFAULT 'pending',
            day7_due_at TIMESTAMP WITH TIME ZONE NOT NULL,
            day7_status VARCHAR(32) DEFAULT 'pending',
            created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
            updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
            CONSTRAINT unique_user_topic_schedule UNIQUE (user_id, topic_id)
          );

          CREATE TABLE IF NOT EXISTS user_revision_attempts (
            id VARCHAR(64) PRIMARY KEY,
            user_id VARCHAR(64) NOT NULL,
            revision_module_id VARCHAR(64) NOT NULL,
            topic_id VARCHAR(64),
            mcq_ids JSONB NOT NULL,
            answers JSONB DEFAULT '{}'::jsonb,
            score NUMERIC(5,2) DEFAULT 0,
            total_questions INT DEFAULT 50,
            time_taken INT DEFAULT 0,
            attempted_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
          );

          CREATE TABLE IF NOT EXISTS notifications (
            id VARCHAR(64) PRIMARY KEY,
            user_id VARCHAR(64) NOT NULL,
            title VARCHAR(255) NOT NULL,
            message TEXT NOT NULL,
            type VARCHAR(64) NOT NULL,
            topic_id VARCHAR(64),
            module_id VARCHAR(64),
            is_read BOOLEAN DEFAULT false,
            created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
          );

          CREATE INDEX IF NOT EXISTS idx_rev_mod_topic ON revision_modules(topic_id);
          CREATE INDEX IF NOT EXISTS idx_rev_mod_active ON revision_modules(is_active);
          CREATE INDEX IF NOT EXISTS idx_rev_sched_user ON user_revision_schedules(user_id);
          CREATE INDEX IF NOT EXISTS idx_rev_sched_day1 ON user_revision_schedules(day1_status, day1_due_at);
          CREATE INDEX IF NOT EXISTS idx_rev_sched_day3 ON user_revision_schedules(day3_status, day3_due_at);
          CREATE INDEX IF NOT EXISTS idx_rev_sched_day7 ON user_revision_schedules(day7_status, day7_due_at);
          CREATE INDEX IF NOT EXISTS idx_notif_user ON notifications(user_id);
          CREATE INDEX IF NOT EXISTS idx_user_rev_attempts_user_topic ON user_revision_attempts(user_id, topic_id, revision_module_id);
        `);

        await pool.query(`INSERT INTO schema_migrations (version) VALUES ('v7') ON CONFLICT DO NOTHING`);
        console.log("Module Revision (Spaced Repetition) migrations (v7) run successfully.");
      } catch (errV7) {
        console.error("Failed to run Module Revision migration v7:", errV7.message);
      }
    }

    // v10_allowed_platforms migration
    const v10Check = await pool.query("SELECT 1 FROM schema_migrations WHERE version = 'v10_allowed_platforms'");
    if (v10Check.rows.length === 0) {
      try {
        await pool.query(`
          ALTER TABLE content_managers ADD COLUMN IF NOT EXISTS allowed_platforms VARCHAR(20) NOT NULL DEFAULT 'all';
          ALTER TABLE admin_users ADD COLUMN IF NOT EXISTS allowed_platforms VARCHAR(20) NOT NULL DEFAULT 'all';
          INSERT INTO schema_migrations (version) VALUES ('v10_allowed_platforms') ON CONFLICT DO NOTHING;
        `);
        console.log("Allowed Platforms (v10) migrations run successfully.");
      } catch (errV10) {
        console.error("Failed to run Allowed Platforms migration v10:", errV10.message);
      }
    }

    // v9_platform_control migration
    const v9Check = await pool.query("SELECT 1 FROM schema_migrations WHERE version = 'v9_platform_control'");
    if (v9Check.rows.length === 0) {
      try {
        await pool.query(`
          ALTER TABLE companies ADD COLUMN IF NOT EXISTS platform VARCHAR(10) NOT NULL DEFAULT 'web';
          ALTER TABLE branches ADD COLUMN IF NOT EXISTS platform VARCHAR(10) NOT NULL DEFAULT 'web';
          ALTER TABLE hierarchy_nodes ADD COLUMN IF NOT EXISTS platform VARCHAR(10) NOT NULL DEFAULT 'web';
          ALTER TABLE modules ADD COLUMN IF NOT EXISTS platform VARCHAR(10) NOT NULL DEFAULT 'web';
          ALTER TABLE plans ADD COLUMN IF NOT EXISTS platform VARCHAR(10) NOT NULL DEFAULT 'web';
          ALTER TABLE exams ADD COLUMN IF NOT EXISTS platform VARCHAR(10) NOT NULL DEFAULT 'web';
          ALTER TABLE placement_mission_cycles ADD COLUMN IF NOT EXISTS platform VARCHAR(10) NOT NULL DEFAULT 'web';
          ALTER TABLE revision_modules ADD COLUMN IF NOT EXISTS platform VARCHAR(10) NOT NULL DEFAULT 'web';
          ALTER TABLE users ALTER COLUMN max_devices SET DEFAULT 999;

          CREATE INDEX IF NOT EXISTS idx_companies_platform ON companies(platform);
          CREATE INDEX IF NOT EXISTS idx_branches_platform ON branches(platform);
          CREATE INDEX IF NOT EXISTS idx_hierarchy_nodes_platform ON hierarchy_nodes(platform);
          CREATE INDEX IF NOT EXISTS idx_modules_platform ON modules(platform);
          CREATE INDEX IF NOT EXISTS idx_plans_platform ON plans(platform);
          CREATE INDEX IF NOT EXISTS idx_exams_platform ON exams(platform);
          CREATE INDEX IF NOT EXISTS idx_placement_mission_cycles_platform ON placement_mission_cycles(platform);
          CREATE INDEX IF NOT EXISTS idx_revision_modules_platform ON revision_modules(platform);

          INSERT INTO schema_migrations (version) VALUES ('v9_platform_control') ON CONFLICT DO NOTHING;
        `);
        console.log("Platform Control (v9) migrations run successfully.");
      } catch (errV9) {
        console.error("Failed to run Platform Control migration v9:", errV9.message);
      }
    }

    // v11: One-time platform cleanup & missing indexes optimization (avoid repeating 8 full-table scans on every server boot)
    const v11Check = await pool.query("SELECT 1 FROM schema_migrations WHERE version = 'v11_platform_cleanup_done'");
    if (v11Check.rows.length === 0) {
      try {
        await pool.query(`
          ALTER TABLE revision_modules ADD COLUMN IF NOT EXISTS platform VARCHAR(10) NOT NULL DEFAULT 'web';
          CREATE INDEX IF NOT EXISTS idx_revision_modules_platform ON revision_modules(platform);
          CREATE INDEX IF NOT EXISTS idx_companies_platform ON companies(platform);
          CREATE INDEX IF NOT EXISTS idx_plans_platform ON plans(platform);
          UPDATE companies SET platform = 'web' WHERE platform IS NULL OR platform = '';
          UPDATE branches SET platform = 'web' WHERE platform IS NULL OR platform = '';
          UPDATE hierarchy_nodes SET platform = 'web' WHERE platform IS NULL OR platform = '';
          UPDATE modules SET platform = 'web' WHERE platform IS NULL OR platform = '';
          UPDATE plans SET platform = 'web' WHERE platform IS NULL OR platform = '';
          UPDATE exams SET platform = 'web' WHERE platform IS NULL OR platform = '';
          UPDATE placement_mission_cycles SET platform = 'web' WHERE platform IS NULL OR platform = '';
          UPDATE revision_modules SET platform = 'web' WHERE platform IS NULL OR platform = '';
          INSERT INTO schema_migrations (version) VALUES ('v11_platform_cleanup_done') ON CONFLICT DO NOTHING;
        `);
        console.log("Database indexing & platform cleanup migration (v11) completed successfully.");
      } catch (safeErr) {
        console.warn("Safety platform sync warning:", safeErr.message);
      }
    }

    // v12: News Posts table creation
    const v12Check = await pool.query("SELECT 1 FROM schema_migrations WHERE version = 'v12_news_posts'");
    if (v12Check.rows.length === 0) {
      try {
        await pool.query(`
          CREATE TABLE IF NOT EXISTS news_posts (
            id VARCHAR(64) PRIMARY KEY,
            title VARCHAR(255) NOT NULL,
            body TEXT NOT NULL,
            image_url TEXT,
            status VARCHAR(32) NOT NULL DEFAULT 'draft',
            platform VARCHAR(10) NOT NULL DEFAULT 'app',
            created_by VARCHAR(64),
            created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
            updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
            published_at TIMESTAMP WITH TIME ZONE
          );

          CREATE INDEX IF NOT EXISTS idx_news_posts_status ON news_posts(status);
          CREATE INDEX IF NOT EXISTS idx_news_posts_platform ON news_posts(platform);
          CREATE INDEX IF NOT EXISTS idx_news_posts_published_at ON news_posts(published_at DESC);
          INSERT INTO schema_migrations (version) VALUES ('v12_news_posts') ON CONFLICT DO NOTHING;
        `);
        console.log("News Posts table (v12) created successfully.");
      } catch (errV12) {
        console.error("Failed to run news_posts migration v12:", errV12.message);
      }
    }
  } catch (err) {
    console.error("Database initialization failed:", err.message);
  }
}

module.exports = {
  initDb
};
