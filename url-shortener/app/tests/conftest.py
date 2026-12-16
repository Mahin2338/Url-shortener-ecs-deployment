from unittest.mock import Mock

import pytest

from src import ddb


@pytest.fixture(autouse=True)
def table(monkeypatch):
    table = Mock()
    monkeypatch.setattr(ddb, "get_table", lambda: table)
    return table
