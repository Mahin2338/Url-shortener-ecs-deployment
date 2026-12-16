from src import ddb


def test_put_mapping(table):
    ddb.put_mapping("abc", "https://example.org")
    table.put_item.assert_called_once_with(
        Item={"id": "abc", "url": "https://example.org"}
    )


def test_get_mapping(table):
    item = {"id": "abc", "url": "https://example.org"}
    table.get_item.return_value = {"Item": item}
    assert ddb.get_mapping("abc") == item
    table.get_item.assert_called_once_with(Key={"id": "abc"})


def test_missing_mapping(table):
    table.get_item.return_value = {}
    assert ddb.get_mapping("missing") is None
