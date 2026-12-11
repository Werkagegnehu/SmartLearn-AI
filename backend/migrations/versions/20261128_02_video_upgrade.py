"""Baseline compatibility revision bridging prior video upgrade state.

Revision ID: 20261128_02_video_upgrade
Revises: None
Create Date: 2026-11-28 12:00:00
"""
from typing import Sequence, Union

revision: str = "20261128_02_video_upgrade"
down_revision: Union[str, Sequence[str], None] = None
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    # Existing databases stamped at 20261128_02_video_upgrade already include prior video columns;
    # fresh databases create all base tables via Base.metadata.create_all or prior initialization.
    pass


def downgrade() -> None:
    pass
