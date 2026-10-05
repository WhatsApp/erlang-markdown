###-----------------------------------------------------------------------------
### %CopyrightBegin%
###
### SPDX-License-Identifier: Apache-2.0
###
### Copyright (c) Meta Platforms, Inc. and affiliates.
### Copyright (c) WhatsApp LLC
###
### Licensed under the Apache License, Version 2.0 (the "License");
### you may not use this file except in compliance with the License.
### You may obtain a copy of the License at
###
###     http://www.apache.org/licenses/LICENSE-2.0
###
### Unless required by applicable law or agreed to in writing, software
### distributed under the License is distributed on an "AS IS" BASIS,
### WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
### See the License for the specific language governing permissions and
### limitations under the License.
###
### %CopyrightEnd%
###-----------------------------------------------------------------------------

"""Command-line interface for codegen."""

import json
from pathlib import Path

import click

from . import CodeGenerator, Root, TestRoot


@click.group()
def main():
    """Command-line utility for codegen and schema validation."""
    pass


@main.command("generate")
@click.argument("config_file", type=click.Path(exists=True))
@click.argument("output_path", type=click.Path())
@click.argument("templates0_path", type=click.Path(exists=True, file_okay=False, dir_okay=True))
@click.argument("templates1_path", type=click.Path(exists=True, file_okay=False, dir_okay=True))
def generate(config_file: str, output_path: str, templates0_path: str, templates1_path: str):
    """Generate Erlang code from YAML configuration using Jinja2."""

    code_generator: CodeGenerator = CodeGenerator(
        signing=False,
        config_file=config_file,
        output_path=output_path,
        templates0_path=templates0_path,
        templates1_path=templates1_path,
    )

    code_generator.render()


@main.command("json-schema")
@click.argument("output_path", type=click.Path())
def json_schema(output_path: str):
    """Generate a JSON schema for the configuration file."""

    Path(output_path).write_text(json.dumps(Root.model_json_schema(), indent=2))
    print(f"Wrote JSON schema to: {output_path}")


@main.command("json-schema-test")
@click.argument("output_path", type=click.Path())
def json_schema(output_path: str):
    """Generate a JSON schema for test cases."""

    Path(output_path).write_text(json.dumps(TestRoot.model_json_schema(), indent=2))
    print(f"Wrote JSON schema to: {output_path}")


@main.command("sign")
@click.argument("config_file", type=click.Path(exists=True))
@click.argument("output_path", type=click.Path())
@click.argument("templates0_path", type=click.Path(exists=True, file_okay=False, dir_okay=True))
@click.argument("templates1_path", type=click.Path(exists=True, file_okay=False, dir_okay=True))
def sign(config_file: str, output_path: str, templates0_path: str, templates1_path: str):
    """Sign Erlang code from YAML configuration using Jinja2."""

    code_generator: CodeGenerator = CodeGenerator(
        signing=True,
        config_file=config_file,
        output_path=output_path,
        templates0_path=templates0_path,
        templates1_path=templates1_path,
    )

    code_generator.sign()


if __name__ == "__main__":
    main()
