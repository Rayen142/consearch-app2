const { Pool } = require('pg');
const fs = require('fs');
require('dotenv').config();

const sql = fs.readFileSync('./init.sql', 'utf8');
const pool = new Pool({ connectionString: process.env.DATABASE_URL || 'postgresql://user:password@localhost:5432/consearchdb' });

async function run() {
  try {
    console.log('Running migrations...');
    await pool.query(sql);
    console.log('Migrations applied successfully');
    process.exit(0);
  } catch (err) {
    console.error('Migration error:', err);
    process.exit(1);
  } finally {
    await pool.end();
  }
}

run();
