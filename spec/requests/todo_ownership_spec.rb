require 'rails_helper'

# A signed-in user must only reach their own todos and items.
RSpec.describe 'Todo ownership', type: :request do
  let(:owner) { User.create!(name: 'Owner', email: 'owner@example.com', password: 'password') }
  let(:other) { User.create!(name: 'Other', email: 'other@example.com', password: 'password') }
  let(:todo) { owner.todos.create!(title: 'Private todo') }
  let(:item) { todo.items.create!(name: 'Private item', done: false) }

  def auth(user)
    { 'Authorization' => token_generator(user.id) }
  end

  describe 'the owner' do
    it 'can read and update the todo' do
      get "/todos/#{todo.id}", headers: auth(owner)
      expect(response).to have_http_status(:ok)

      put "/todos/#{todo.id}", params: { title: 'Renamed' }, headers: auth(owner)
      expect(response).to have_http_status(:no_content)
      expect(todo.reload.title).to eq('Renamed')
    end

    it 'can add, read, update and delete an item' do
      post "/todos/#{todo.id}/items", params: { name: 'New item' }, headers: auth(owner)
      expect(response).to have_http_status(:created)

      get "/todos/#{todo.id}/items/#{item.id}", headers: auth(owner)
      expect(response).to have_http_status(:ok)

      put "/todos/#{todo.id}/items/#{item.id}", params: { done: true }, headers: auth(owner)
      expect(item.reload.done).to be(true)

      delete "/todos/#{todo.id}/items/#{item.id}", headers: auth(owner)
      expect(Item.exists?(item.id)).to be(false)
    end

    it 'can delete the todo' do
      delete "/todos/#{todo.id}", headers: auth(owner)
      expect(Todo.exists?(todo.id)).to be(false)
    end
  end

  describe 'another signed-in user' do
    it 'cannot read, update or delete the todo' do
      get "/todos/#{todo.id}", headers: auth(other)
      expect(response).to have_http_status(:not_found)

      put "/todos/#{todo.id}", params: { title: 'Changed' }, headers: auth(other)
      expect(response).to have_http_status(:not_found)
      expect(todo.reload.title).to eq('Private todo')

      delete "/todos/#{todo.id}", headers: auth(other)
      expect(response).to have_http_status(:not_found)
      expect(Todo.exists?(todo.id)).to be(true)
    end

    it 'cannot create an item in the todo' do
      post "/todos/#{todo.id}/items", params: { name: 'Intruder' }, headers: auth(other)
      expect(response).to have_http_status(:not_found)
      expect(todo.items.count).to eq(0)
    end

    it 'cannot read, update or delete an item' do
      path = "/todos/#{todo.id}/items/#{item.id}"

      get path, headers: auth(other)
      expect(response).to have_http_status(:not_found)

      put path, params: { name: 'Changed' }, headers: auth(other)
      expect(response).to have_http_status(:not_found)
      expect(item.reload.name).to eq('Private item')

      delete path, headers: auth(other)
      expect(response).to have_http_status(:not_found)
      expect(Item.exists?(item.id)).to be(true)
    end
  end
end
