"""Demo data script for Project Echo backend."""
import asyncio
import json
import uuid
from pathlib import Path

# Add the backend directory to the path
import sys
sys.path.insert(0, str(Path(__file__).parent))

from app import init_db, db_execute, db_fetch_all, KnowledgeRecord, AnswerResponse
from datetime import datetime

DB_PATH = Path(__file__).parent / "database" / "echo.db"


def init_demo_data():
    """Initialize the database and add demo records."""
    # Initialize database
    init_db()
    
    # Demo records as specified in the walkthrough
    records = [
        {
            "id": "rec-001",
            "title": "Meeting Decision - Q1 Planning",
            "content": "During the Q1 planning meeting, the team decided to adopt the new ETL pipeline for processing sensor data. The decision was made after evaluating three alternative approaches and selecting the one with the best performance-to-cost ratio. Key stakeholders present: Alice (Lead), Bob (Architect), Carol (Product Owner).",
            "source_type": "note",
            "source_path": None,
            "project": "Project Mercury",
            "date_recorded": "2024-02-15",
        },
        {
            "id": "rec-002",
            "title": "Technical Report - System Architecture",
            "content": "The new ETL pipeline consists of three stages: extraction, transformation, and loading. The extraction phase pulls data from IoT sensors every 30 seconds. The transformation phase normalizes the data and removes outliers. The loading phase stores the processed data in the central database for analysis. Expected latency: less than 5 seconds from sensor reading to database entry.",
            "source_type": "note",
            "source_path": None,
            "project": "Project Mercury",
            "date_recorded": "2024-03-01",
        },
        {
            "id": "rec-003",
            "title": "Project Update - Q2 Goals",
            "content": "For Q2, the focus will be on expanding sensor coverage to 50 additional nodes and implementing the machine learning classification model for anomaly detection. The team will also conduct user acceptance testing with the operations team.",
            "source_type": "note",
            "source_path": None,
            "project": "Project Mercury",
            "date_recorded": "2024-03-15",
        },
    ]
    
    for record in records:
        # Check if record already exists
        existing = db_fetch_one(
            "SELECT id FROM records WHERE id = ?",
            (record["id"],)
        )
        if existing:
            continue
        
        date_added = datetime.utcnow().strftime("%Y-%m-%d %H:%M:%S")
        
        db_execute(
            """INSERT INTO records 
               (id, title, content, source_type, source_path, project, date_added, date_recorded, metadata)
               VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)""",
            (
                record["id"],
                record["title"],
                record["content"],
                record["source_type"],
                record["source_path"],
                record["project"],
                date_added,
                record["date_recorded"],
                json.dumps({})  # empty metadata
            )
        )
        
        # Add to timeline
        timeline_id = str(uuid.uuid4())
        db_execute(
            """INSERT INTO timeline 
               (id, record_id, title, date, type, content)
               VALUES (?, ?, ?, ?, ?, ?)""",
            (timeline_id, record["id"], record["title"], date_added, "update", record["content"][:200])
        )
    
    print("Demo data inserted successfully!")


if __name__ == "__main__":
    init_demo_data()