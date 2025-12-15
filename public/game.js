class GameClient {
    constructor() {
        this.baseUrl = '';
        this.hexagons = {};
        this.pieces = {};
        this.selectedPiece = null;
        this.init();
    }

    async init() {
        await this.loadBoard();
        await this.createBoard();
        await this.updateGameState();
        this.setupEventListeners();
    }

    async loadBoard() {
        const response = await fetch('/api/board');
        const boardData = await response.json();
        boardData.forEach(hex => {
            this.hexagons[`${hex.x_grid},${hex.y_grid}`] = hex;
        });
    }

    setupEventListeners() {
        document.getElementById('reset').addEventListener('click', () => this.resetGame());
        document.getElementById('automove').addEventListener('click', () => this.botMove());
    }

    createBoard() {
        const board = document.getElementById('game-board');
        Object.entries(this.hexagons).forEach(([_, hex]) => {
            this.createHexagon(hex);
        });
    }

    createHexagon(hex) {
        const board = document.getElementById('game-board');
        const hexElement = document.createElement('div');
        hexElement.className = 'hexagon';
        hexElement.x_grid = `hex-${hex.x_grid}`;
        hexElement.y_grid = `hex-${hex.y_grid}`;
        hexElement.id = `hex-${hex.x_grid},${hex.y_grid}`;
        
        hexElement.style.left = `${hex.x - hex.width/2}px`;
        hexElement.style.top = `${hex.y - hex.height/2}px`;
        hexElement.style.width = `${hex.width}px`;
        hexElement.style.height = `${hex.height}px`;
        
        hexElement.addEventListener('click', () => this.onHexagonClick(hex.x_grid, hex.y_grid));
        board.appendChild(hexElement);
    }

    createPiece(x_grid, y_grid, color, type) {
        const board = document.getElementById('game-board');
        
        const oldPiece = document.getElementById(`piece-${x_grid},${y_grid}`);
        if (oldPiece) oldPiece.remove();
        
        const piece = document.createElement('div');
        piece.id = `piece-${x_grid},${y_grid}`;
        piece.className = `piece ${color}`;
        piece.x_grid = `piece-${x_grid}`;
        piece.y_grid = `piece-${y_grid}`;
        
        if (type === 'queen') {
            piece.classList.add('queen');
        }

        piece.addEventListener('click', (e) => {
            e.stopPropagation();
            this.selectPiece(x_grid, y_grid);
        });
        
        piece.style.pointerEvents = 'auto';
        piece.style.cursor = 'pointer';
        
        this.updatePiecePosition(piece, x_grid, y_grid);
        board.appendChild(piece);
        this.pieces[`piece-${x_grid},${y_grid}`] = { x_grid, y_grid };
    }

    selectPiece(x_grid, y_grid) {
        this.clearSelection();
        this.selectedPiece = {x_grid, y_grid}
        const pieceElement = document.getElementById(`piece-${x_grid},${y_grid}`);
        console.log('Selected piece:', pieceElement); // debug
        if (pieceElement) {
            pieceElement.classList.add('selected');
            this.highlightPossibleMoves(x_grid, y_grid);
        }
    }

    updatePiecePosition(pieceElement, x_grid, y_grid) {
        const hex = this.hexagons[`${x_grid},${y_grid}`];
        if (pieceElement && hex) {
            const pieceSize = 50;
            pieceElement.style.left = `${hex.x - pieceSize/2}px`;
            pieceElement.style.top = `${hex.y - pieceSize/2}px`;
        }
    }

    async highlightPossibleMoves(x_grid, y_grid) {
        const response = await fetch(`/api/possible_moves?x_grid=${x_grid}&y_grid=${y_grid}`);
        const data = await response.json();
        this.clearHighlightedMoves();
        
        if (data && data.possible_moves && Array.isArray(data.possible_moves)) {
            console.log('possible moves', data.possible_moves); // debug
            data.possible_moves.forEach(pos => {
                const hex = document.getElementById(`hex-${pos.x},${pos.y}`);
                if (hex) {
                    hex.classList.add('possible-move');
                }
            });
        }
    }

    clearHighlightedMoves() {
        document.querySelectorAll('.hexagon.possible-move').forEach(hex => {
            hex.classList.remove('possible-move');
        });
    }

    async updateGameState() {
        const state = await this.fetchGameState();
        this.clearHighlightedMoves();
        if (state) {
            this.updateDisplay(state);
        }
    }

    async fetchGameState() {
        const response = await fetch('/api/state');
        return await response.json();
    }

    updateDisplay(state) {
        Object.keys(this.pieces).forEach(id => {
            const piece = document.getElementById(id);
            if (piece) piece.remove();
        });
        this.pieces = {};

        if (state.pieces) {
            state.pieces.forEach(pieceData => {
                this.createPiece(pieceData.x, pieceData.y, pieceData.color, pieceData.type);
            });
        }
    }

    clearSelection() {
        this.selectedPiece = null;
        document.querySelectorAll('.piece.selected').forEach(piece => {
            piece.classList.remove('selected');
        });
        this.clearHighlightedMoves();
    }

    async resetGame() {
        const response = await fetch('/api/reset', { method: 'POST' });
        const state = await response.json();
        this.updateDisplay(state);
        this.clearSelection();
    }

    async botMove() {
        const button = document.getElementById('automove');
        const resetButton = document.getElementById('reset');
        
        button.disabled = true;
        resetButton.disabled = true;
        button.classList.add('disabled');
        resetButton.classList.add('disabled');
        
        try {
            const response = await fetch('/api/bot_move', { method: 'POST' });
            const state = await response.json();
            this.updateDisplay(state);
        } catch (error) {
            console.error('Error:', error);
        } finally {
            button.disabled = false;
            resetButton.disabled = false;
            button.classList.remove('disabled');
            resetButton.classList.remove('disabled');
        }
    }

    async onHexagonClick(x_to, y_to) {
        if (this.selectedPiece) {
            const response = await fetch('/api/move', {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({
                    x: parseInt(this.selectedPiece.x_grid),
                    y: parseInt(this.selectedPiece.y_grid),
                    x_move: parseInt(x_to),
                    y_move: parseInt(y_to)
                })
            });
                
            if (response.ok) {
                const state = await response.json();
                this.updateDisplay(state);
                this.clearSelection();
            }
        }
    }
}

document.addEventListener('DOMContentLoaded', () => {
    new GameClient();
});
