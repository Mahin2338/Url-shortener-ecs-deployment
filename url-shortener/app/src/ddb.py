import os
from functools import cache

import boto3


@cache
def get_table():
    return boto3.resource("dynamodb").Table(os.environ["TABLE_NAME"])


def put_mapping(short_id: str, url: str):
    get_table().put_item(Item={"id": short_id, "url": url})


def get_mapping(short_id: str):
    return get_table().get_item(Key={"id": short_id}).get("Item")
