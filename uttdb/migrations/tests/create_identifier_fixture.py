"""Create the tiny ignored native OGR fixture; never overwrite different bytes/data."""
import json
from pathlib import Path


target = Path(__file__).resolve().parents[2] / 'source-files' / 'utt_identifier_fixture.geojson'
fixture = {
    'type': 'FeatureCollection', 'name': 'utt_identifier_fixture',
    'features': [{
        'type': 'Feature', 'id': 7,
        'properties': {'id': 'one', 'fid': 987654321, 'row_id': 99,
                       'import_id': 88, 'utt_txn': 'published range', 'utt_key': 'published key'},
        'geometry': {'type': 'Point', 'coordinates': [13.4, 52.5]},
    }],
}
target.parent.mkdir(parents=True, exist_ok=True)
if target.exists():
    if json.loads(target.read_text(encoding='utf-8')) != fixture:
        raise SystemExit('Refusing to overwrite a different existing identifier fixture.')
else:
    target.write_text(json.dumps(fixture), encoding='utf-8')
print(f'Identifier fixture ready: {target}')
