# Usage: python build_openings.py <clone of lichess-org/chess-openings (CC0)> <out.tsv>   (needs `chess`)
import csv, sys, chess
book = {}
for f in 'abcde':
    for row in csv.DictReader(open(f'{sys.argv[1]}/{f}.tsv'), delimiter='\t'):
        board = chess.Board()
        for token in row['pgn'].split():
            if not token.endswith('.'):
                board.push_san(token)
                key = ' '.join(board.fen().split()[:3])
                book.setdefault(key, '')
        name, _, variation = row['name'].partition(': ')
        book[key] = '\t'.join((row['eco'], name, variation, row['pgn']))
with open(sys.argv[2], 'w') as out:
    out.writelines(f'{k}\t{v}\n' if v else f'{k}\n' for k, v in sorted(book.items()))
named = [v for v in book.values() if v]
print(len(book), 'positions,', len(named), 'named,', len({v[:3] for v in named}), 'ECO codes')
