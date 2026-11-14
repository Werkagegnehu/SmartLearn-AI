from sqlalchemy import Column, Integer, String, Text, Boolean, DateTime, ForeignKey, Float, Date
from sqlalchemy.orm import relationship
from sqlalchemy.sql import func
from app.database.session import Base

class StudySession(Base):
    __tablename__ = "study_sessions"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    session_type = Column(String, default="pomodoro") # pomodoro, deep_work, revision, practice
    duration_minutes = Column(Integer, default=25)
    subject = Column(String, default="General")
    notes = Column(Text, nullable=True)
    completed_at = Column(DateTime(timezone=True), server_default=func.now())

    user = relationship("User")

class DailyStudyMetric(Base):
    __tablename__ = "daily_study_metrics"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    metric_date = Column(Date, nullable=False, default=func.current_date())
    study_minutes = Column(Integer, default=0)
    lessons_completed = Column(Integer, default=0)
    quizzes_taken = Column(Integer, default=0)
    quiz_average_score = Column(Float, default=0.0)
    xp_earned = Column(Integer, default=0)

    user = relationship("User")

class TopicPerformance(Base):
    __tablename__ = "topic_performances"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    topic_name = Column(String, nullable=False)
    subject = Column(String, default="General")
    mastery_percentage = Column(Float, default=50.0) # 0 to 100
    is_weak_topic = Column(Boolean, default=False)
    last_practiced_at = Column(DateTime(timezone=True), server_default=func.now())

    user = relationship("User")

class Achievement(Base):
    __tablename__ = "achievements"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    badge_key = Column(String, nullable=False)
    title = Column(String, nullable=False)
    description = Column(String, nullable=False)
    icon_name = Column(String, default="military_tech")
    category = Column(String, default="learning")
    earned_at = Column(DateTime(timezone=True), server_default=func.now())

    user = relationship("User")
